import { serve } from "https://deno.land/std@0.168.0/http/server.ts"
import { createClient } from 'https://esm.sh/@supabase/supabase-js@2'

serve(async (req) => {
  const supabaseClient = createClient(
    Deno.env.get('SUPABASE_URL') ?? '',
    Deno.env.get('SUPABASE_ANON_KEY') ?? '',
    { global: { headers: { Authorization: req.headers.get('Authorization')! } } }
  )

  const { data: isAdmin } = await supabaseClient.rpc('is_admin')
  if (!isAdmin) {
    return new Response(JSON.stringify({ error: 'Unauthorized' }), { status: 403 })
  }

  const { title, body, target } = await req.json()
  if (!title || !body) {
    return new Response(JSON.stringify({ error: 'Missing title or body' }), { status: 400 })
  }

  const ONESIGNAL_APP_ID = Deno.env.get('ONESIGNAL_APP_ID')
  const ONESIGNAL_REST_API_KEY = Deno.env.get('ONESIGNAL_REST_API_KEY')

  const segments = target === 'clients' ? ['Clients'] : target === 'pros' ? ['Pros'] : ['All']

  const res = await fetch('https://api.onesignal.com/notifications', {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
      'Authorization': `Key ${ONESIGNAL_REST_API_KEY}`
    },
    body: JSON.stringify({
      app_id: ONESIGNAL_APP_ID,
      included_segments: segments,
      headings: { en: title, fr: title },
      contents: { en: body, fr: body }
    })
  })

  const data = await res.json()
  return new Response(JSON.stringify(data), { headers: { 'Content-Type': 'application/json' } })
})
