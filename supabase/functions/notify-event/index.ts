import { serve } from "https://deno.land/std@0.168.0/http/server.ts"
import { createClient } from 'https://esm.sh/@supabase/supabase-js@2'

// Push notification to the OTHER party of an order, a chat message or a
// support reply. The app only names the event; everything else is read back
// with the caller's own rights, so nobody can choose a recipient or a text.
//
// Requires Phase 10K: an order without a professional goes to all those it was
// offered to. Deploy it after that migration.

const reply = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { 'Content-Type': 'application/json' },
  })

// `data` tells the app what to open: see notification_target.dart.
type Push = {
  to: string[]
  key: string
  fr: [string, string]
  ar: [string, string]
  data: { requestId?: string; kind?: 'request' | 'offer' | 'chat' }
}

// Same event = same key: OneSignal never sends it twice.
async function idempotencyKey(text: string) {
  const hash = new Uint8Array(await crypto.subtle.digest('SHA-256', new TextEncoder().encode(text)))
  hash[6] = (hash[6] & 0x0f) | 0x40
  hash[8] = (hash[8] & 0x3f) | 0x80
  const hex = [...hash.slice(0, 16)].map((b) => b.toString(16).padStart(2, '0')).join('')
  return `${hex.slice(0, 8)}-${hex.slice(8, 12)}-${hex.slice(12, 16)}-${hex.slice(16, 20)}-${hex.slice(20)}`
}

// deno-lint-ignore no-explicit-any
function orderPush(o: any, caller: string): Push | null {
  const client = o.client_name || 'Client'
  const pro = o.pro_name || 'Le professionnel'
  const proAr = o.pro_name || 'المحترف'
  const toPro = caller === o.client_id
  const texts: Record<string, { toPro: boolean; fr: [string, string]; ar: [string, string] }> = {
    pending: {
      toPro: true,
      fr: ['Nouvelle demande', `${client} : ${o.service_title_fr}`],
      ar: ['طلب جديد', `${client}: ${o.service_title_ar}`],
    },
    cancelled: {
      toPro: true,
      fr: ['Demande annulée', `${client} a annulé sa demande.`],
      ar: ['تم إلغاء الطلب', `قام ${client} بإلغاء طلبه.`],
    },
    accepted: {
      toPro: false,
      fr: ['Demande acceptée', `${pro} a accepté votre demande.`],
      ar: ['تم قبول طلبك', `قبل ${proAr} طلبك.`],
    },
    refused: {
      toPro: false,
      fr: ['Demande refusée', `${pro} n'est pas disponible. Choisissez un autre professionnel.`],
      ar: ['تم رفض الطلب', `${proAr} غير متاح. اختر محترفًا آخر.`],
    },
    en_route: {
      toPro: false,
      fr: ['En route', `${pro} est en route vers vous.`],
      ar: ['في الطريق', `${proAr} في الطريق إليك.`],
    },
    arrived: {
      toPro: false,
      fr: ['Professionnel arrivé', `${pro} est arrivé.`],
      ar: ['وصل المحترف', `وصل ${proAr}.`],
    },
    completed: {
      toPro: false,
      fr: ['Service terminé', `Donnez votre avis sur ${pro}.`],
      ar: ['انتهت الخدمة', `قيّم ${proAr}.`],
    },
  }
  const text = texts[o.status]
  if (!text || text.toPro !== toPro || (toPro && !o.pro_id)) return null
  return {
    to: [toPro ? o.pro_id : o.client_id],
    key: `order:${o.id}:${o.status}`,
    fr: text.fr,
    ar: text.ar,
    data: { requestId: o.id, kind: 'request' },
  }
}

serve(async (req) => {
  const authorization = req.headers.get('Authorization') ?? ''
  const db = createClient(
    Deno.env.get('SUPABASE_URL') ?? '',
    Deno.env.get('SUPABASE_ANON_KEY') ?? '',
    { global: { headers: { Authorization: authorization } } }
  )
  const { data: auth } = await db.auth.getUser(authorization.replace(/^Bearer /i, ''))
  const caller = auth?.user?.id
  if (!caller) return reply({ error: 'Unauthorized' }, 401)

  const appId = Deno.env.get('ONESIGNAL_APP_ID')
  const apiKey = Deno.env.get('ONESIGNAL_REST_API_KEY')
  if (!appId || !apiKey) return reply({ error: 'OneSignal is not configured' }, 503)

  const { event, id } = await req.json().catch(() => ({}))
  if (typeof id !== 'string') return reply({ error: 'Missing id' }, 400)

  let push: Push | null = null
  const orderColumns = 'id, status, client_id, pro_id, client_name, pro_name, service_title_fr, service_title_ar, governorate'

  if (event === 'order') {
    const { data: order } = await db.from('orders').select(orderColumns).eq('id', id).maybeSingle()
    if (order && !order.pro_id && order.status === 'pending') {
      // The server answers only to the client who sent it.
      const { data: pros } = await db.rpc('open_order_recipients', { p_order_id: id })
      push = {
        to: pros ?? [],
        key: `order:${id}:open`,
        fr: ['Nouvelle demande', `${order.service_title_fr}, ${order.governorate}. Le premier qui accepte la prend.`],
        ar: ['طلب جديد', `${order.service_title_ar}. أول من يقبل يأخذه.`],
        data: { requestId: id, kind: 'offer' },
      }
    } else if (order) push = orderPush(order, caller)
  } else if (event === 'message') {
    const { data: message } = await db.from('messages')
      .select('id, request_id, sender_id').eq('id', id).maybeSingle()
    if (message && message.sender_id === caller) {
      const { data: order } = await db.from('orders').select(orderColumns)
        .eq('id', message.request_id).maybeSingle()
      if (order) {
        const fromClient = caller === order.client_id
        const name = (fromClient ? order.client_name : order.pro_name) || 'Allo Service'
        push = {
          to: [fromClient ? order.pro_id : order.client_id],
          key: `message:${id}`,
          fr: ['Nouveau message', `${name} vous a écrit.`],
          ar: ['رسالة جديدة', `رسالة جديدة من ${name}.`],
          data: { requestId: order.id, kind: 'chat' },
        }
      }
    }
  } else if (event === 'support') {
    const { data: isAdmin } = await db.rpc('is_admin')
    const { data: message } = isAdmin
      ? await db.from('support_messages')
        .select('id, from_admin, support_tickets(user_id, subject)').eq('id', id).maybeSingle()
      : { data: null }
    // deno-lint-ignore no-explicit-any
    const ticket = (message as any)?.support_tickets
    if (message?.from_admin && ticket) {
      push = {
        to: [ticket.user_id],
        key: `support:${id}`,
        fr: ['Réponse du support', ticket.subject],
        ar: ['رد من الدعم', ticket.subject],
        data: {},
      }
    }
  }
  if (!push?.to.length) return reply({ skipped: true })

  const res = await fetch('https://api.onesignal.com/notifications', {
    method: 'POST',
    headers: { 'Content-Type': 'application/json', 'Authorization': `Key ${apiKey}` },
    body: JSON.stringify({
      app_id: appId,
      target_channel: 'push',
      include_aliases: { external_id: push.to },
      idempotency_key: await idempotencyKey(push.key),
      headings: { en: push.fr[0], fr: push.fr[0], ar: push.ar[0] },
      contents: { en: push.fr[1], fr: push.fr[1], ar: push.ar[1] },
      data: push.data,
      // Created by the app (MainActivity): rings and shows over the screen.
      existing_android_channel_id: 'allo_urgent',
      // An open order that arrives an hour late is probably taken.
      ...(push.data.kind === 'offer' ? { ttl: 3600 } : {}),
    }),
  })
  const data = await res.json()
  console.log(`${push.key} to ${push.to.length}: ${res.status} ${data.id ? 'sent' : 'not sent'}`, data.errors ?? '')
  return reply({ sent: Boolean(data.id), errors: data.errors }, res.ok ? 200 : 502)
})
