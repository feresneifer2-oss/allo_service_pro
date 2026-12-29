import { serve } from "https://deno.land/std@0.168.0/http/server.ts"
import { createClient } from 'https://esm.sh/@supabase/supabase-js@2'

const reply = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { 'Content-Type': 'application/json' },
  })

serve(async (req) => {
  const supabaseClient = createClient(
    Deno.env.get('SUPABASE_URL') ?? '',
    Deno.env.get('SUPABASE_ANON_KEY') ?? '',
    { global: { headers: { Authorization: req.headers.get('Authorization') ?? '' } } }
  )

  const { data: isAdmin } = await supabaseClient.rpc('is_admin')
  if (!isAdmin) return reply({ error: 'Unauthorized' }, 403)

  const { title, body, target } = await req.json()
  if (!title || !body) return reply({ error: 'Missing title or body' }, 400)

  const appId = Deno.env.get('ONESIGNAL_APP_ID')
  const apiKey = Deno.env.get('ONESIGNAL_REST_API_KEY')
  if (!appId || !apiKey) return reply({ error: 'OneSignal is not configured' }, 503)

  // The app tags every signed-in device with role = client | pro.
  const role = target === 'clients' ? 'client' : target === 'pros' ? 'pro' : null
  const audience = role
    ? { filters: [{ field: 'tag', key: 'role', relation: '=', value: role }] }
    : { included_segments: ['Total Subscriptions'] }

  const res = await fetch('https://api.onesignal.com/notifications', {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
      'Authorization': `Key ${apiKey}`,
    },
    body: JSON.stringify({
      app_id: appId,
      target_channel: 'push',
      ...audience,
      headings: { en: title, fr: title },
      contents: { en: body, fr: body },
    }),
  })

  // OneSignal answers 200 with no id when nothing was sent.
  const data = await res.json()
  return reply(data, res.ok && data.id ? 200 : 502)
})
