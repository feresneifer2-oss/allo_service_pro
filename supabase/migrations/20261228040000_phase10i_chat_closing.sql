-- ============================================================================
-- PHASE 10I - WHEN A CHAT CLOSES
-- ============================================================================
-- The delay lived on each phone and started again at every launch: no chat
-- ever closed, and the administrator's choice stayed on their own phone.
--   1. One shared setting: hours a chat stays open after the appointment.
--   2. The server refuses a message once the chat is closed, or when the order
--      is not running (waiting, refused, cancelled, finished).
--
-- Reading old messages is unchanged.
-- APPLY: supabase db push | SQL editor (idempotent).
-- ============================================================================

begin;

-- One row only.
create table if not exists public.app_settings (
  id               boolean primary key default true check (id),
  chat_close_hours integer not null default 96
                   check (chat_close_hours between 24 and 720)
);
insert into public.app_settings (id) values (true) on conflict do nothing;

alter table public.app_settings enable row level security;
revoke all on public.app_settings from anon, authenticated;
grant select, update (chat_close_hours) on public.app_settings to authenticated;

drop policy if exists app_settings_read on public.app_settings;
create policy app_settings_read on public.app_settings
  for select to authenticated using (true);
drop policy if exists app_settings_admin_update on public.app_settings;
create policy app_settings_admin_update on public.app_settings
  for update to authenticated
  using (public.is_admin()) with check (public.is_admin());

-- True for a participant of a running order whose chat is still open.
create or replace function public.can_write_in_chat(p_order_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public, pg_temp
as $$
  select exists (
    select 1
      from public.orders o
      cross join public.app_settings s
     where o.id = p_order_id
       and auth.uid() in (o.client_id, o.pro_id)
       and o.status in ('accepted', 'en_route', 'arrived', 'in_progress')
       and now() < o.scheduled_at + make_interval(hours => s.chat_close_hours)
  );
$$;
revoke all on function public.can_write_in_chat(uuid)
  from public, anon, authenticated;
grant execute on function public.can_write_in_chat(uuid) to authenticated;

drop policy if exists messages_insert_participant on public.messages;
create policy messages_insert_participant on public.messages
  for insert to authenticated
  with check (sender_id = auth.uid() and public.can_write_in_chat(request_id));

commit;
