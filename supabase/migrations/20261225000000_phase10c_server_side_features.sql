-- ============================================================================
-- PHASE 10C - SERVER-SIDE DATA THAT USED TO LIVE ON ONE PHONE
-- ============================================================================
--   1. Support tickets and their messages.
--   2. Admin edits of the service catalog.
--   3. Uniform delivery requests.
--   4. Account suspension + the cancellation ban (enforced on new orders).
--   5. Self-service account deletion (required by the app stores).
--
-- Requires Phase 10A/10B. APPLY: supabase db push | SQL editor (idempotent).
-- ============================================================================

begin;

-- -- 1. Support -----------------------------------------------------------------
create table if not exists public.support_tickets (
  id          uuid primary key default gen_random_uuid(),
  user_id     uuid not null default auth.uid()
              references public.profiles (id) on delete cascade,
  sender_name text not null default '',
  is_pro      boolean not null default false,
  subject     text not null check (char_length(subject) between 1 and 200),
  status      text not null default 'open'
              check (status in ('open', 'in_review', 'resolved')),
  created_at  timestamptz not null default now()
);

create table if not exists public.support_messages (
  id         uuid primary key default gen_random_uuid(),
  ticket_id  uuid not null
             references public.support_tickets (id) on delete cascade,
  from_admin boolean not null default false,
  body       text not null check (char_length(body) between 1 and 4000),
  created_at timestamptz not null default clock_timestamp()
);

alter table public.support_tickets  enable row level security;
alter table public.support_messages enable row level security;

revoke all on public.support_tickets, public.support_messages
  from anon, authenticated;
grant select, insert on public.support_tickets, public.support_messages
  to authenticated;
grant update (status) on public.support_tickets to authenticated;

drop policy if exists support_tickets_select on public.support_tickets;
create policy support_tickets_select on public.support_tickets
  for select to authenticated
  using (user_id = auth.uid() or public.is_admin());

drop policy if exists support_tickets_insert on public.support_tickets;
create policy support_tickets_insert on public.support_tickets
  for insert to authenticated
  with check (user_id = auth.uid() and status = 'open');

drop policy if exists support_tickets_admin_update on public.support_tickets;
create policy support_tickets_admin_update on public.support_tickets
  for update to authenticated
  using (public.is_admin()) with check (public.is_admin());

drop policy if exists support_messages_select on public.support_messages;
create policy support_messages_select on public.support_messages
  for select to authenticated
  using (exists (select 1 from public.support_tickets t
                  where t.id = ticket_id
                    and (t.user_id = auth.uid() or public.is_admin())));

drop policy if exists support_messages_insert on public.support_messages;
create policy support_messages_insert on public.support_messages
  for insert to authenticated
  with check (exists (
    select 1 from public.support_tickets t
     where t.id = ticket_id
       and t.status <> 'resolved'
       and ((not from_admin and t.user_id = auth.uid())
            or (from_admin and public.is_admin()))));

create or replace function public.support_mark_in_review()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
  update public.support_tickets set status = 'in_review'
   where id = new.ticket_id and status = 'open';
  return new;
end;
$$;

drop trigger if exists support_mark_in_review_trg on public.support_messages;
create trigger support_mark_in_review_trg
after insert on public.support_messages
for each row when (new.from_admin)
execute function public.support_mark_in_review();

-- -- 2. Catalog overrides -------------------------------------------------------
-- The app ships a built-in catalog; a row here renames, adds or hides an entry.
create table if not exists public.catalog_entries (
  kind        text not null check (kind in ('category', 'service')),
  id          text not null check (char_length(id) between 1 and 80),
  category_id text,
  name_fr     text not null default '',
  name_ar     text not null default '',
  deleted     boolean not null default false,
  primary key (kind, id)
);

alter table public.catalog_entries enable row level security;
revoke all on public.catalog_entries from anon, authenticated;
grant select on public.catalog_entries to anon, authenticated;
grant insert, update on public.catalog_entries to authenticated;

drop policy if exists catalog_entries_read on public.catalog_entries;
create policy catalog_entries_read on public.catalog_entries
  for select to anon, authenticated using (true);
drop policy if exists catalog_entries_admin_insert on public.catalog_entries;
create policy catalog_entries_admin_insert on public.catalog_entries
  for insert to authenticated with check (public.is_admin());
drop policy if exists catalog_entries_admin_update on public.catalog_entries;
create policy catalog_entries_admin_update on public.catalog_entries
  for update to authenticated
  using (public.is_admin()) with check (public.is_admin());

-- -- 3. Uniform requests (admin notebook) ---------------------------------------
create table if not exists public.uniform_requests (
  id           uuid primary key default gen_random_uuid(),
  pro_name     text not null check (char_length(pro_name) between 1 and 200),
  address      text not null check (char_length(address) between 1 and 500),
  status       text not null default 'pending'
               check (status in ('pending', 'shipped', 'delivered')),
  requested_at timestamptz not null default now(),
  shipped_at   timestamptz,
  delivered_at timestamptz
);

alter table public.uniform_requests enable row level security;
revoke all on public.uniform_requests from anon, authenticated;
grant select, insert, update, delete on public.uniform_requests
  to authenticated;

drop policy if exists uniform_requests_admin on public.uniform_requests;
create policy uniform_requests_admin on public.uniform_requests
  for all to authenticated
  using (public.is_admin()) with check (public.is_admin());

-- -- 4. Suspension and cancellation ban ----------------------------------------
create table if not exists public.user_blocks (
  user_id   uuid primary key references public.profiles (id) on delete cascade,
  suspended boolean not null default false,
  -- cancellations already pardoned by an administrator
  forgiven  integer not null default 0
);

alter table public.user_blocks enable row level security;
revoke all on public.user_blocks from anon, authenticated;

-- Internal: not callable from the API.
create or replace function public.is_blocked(p_user_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public, pg_temp
as $$
  select exists (select 1 from public.user_blocks b
                  where b.user_id = p_user_id and b.suspended)
      or (select count(*) from public.orders o
           where o.client_id = p_user_id and o.status = 'cancelled')
         - coalesce((select b.forgiven from public.user_blocks b
                      where b.user_id = p_user_id), 0) >= 50;
$$;
revoke all on function public.is_blocked(uuid) from public, anon, authenticated;

create or replace function public.am_i_blocked()
returns boolean
language sql
stable
security definer
set search_path = public, pg_temp
as $$ select public.is_blocked(auth.uid()); $$;
revoke all on function public.am_i_blocked() from public, anon, authenticated;
grant execute on function public.am_i_blocked() to authenticated;

create or replace function public.orders_guard_blocked()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
  if auth.uid() is null then
    return new;
  end if;
  if public.is_blocked(new.client_id) then
    raise exception 'client_blocked' using errcode = '42501';
  end if;
  if exists (select 1 from public.user_blocks b
              where b.user_id = new.pro_id and b.suspended) then
    raise exception 'pro_unavailable' using errcode = 'P0001';
  end if;
  return new;
end;
$$;

drop trigger if exists orders_guard_blocked_trg on public.orders;
create trigger orders_guard_blocked_trg
before insert on public.orders
for each row execute function public.orders_guard_blocked();

create or replace function public.admin_set_suspension(
  p_user_id   uuid,
  p_suspended boolean
)
returns void
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_cancelled integer;
begin
  if not public.is_admin() then
    raise exception 'admin_set_suspension: caller is not an administrator'
      using errcode = '42501';
  end if;
  -- Re-activating also pardons the cancellations counted so far.
  select count(*) into v_cancelled from public.orders
   where client_id = p_user_id and status = 'cancelled';
  insert into public.user_blocks as b (user_id, suspended, forgiven)
  values (p_user_id, p_suspended,
          case when p_suspended then 0 else v_cancelled end)
  on conflict (user_id) do update
     set suspended = excluded.suspended,
         forgiven  = case when excluded.suspended then b.forgiven
                          else excluded.forgiven end;
end;
$$;
revoke all on function public.admin_set_suspension(uuid, boolean)
  from public, anon, authenticated;
grant execute on function public.admin_set_suspension(uuid, boolean)
  to authenticated;

create or replace function public.admin_list_clients()
returns table (
  id        uuid,
  name      text,
  phone     text,
  email     text,
  suspended boolean
)
language plpgsql
stable
security definer
set search_path = public, pg_temp
as $$
begin
  if not public.is_admin() then
    raise exception 'admin_list_clients: caller is not an administrator'
      using errcode = '42501';
  end if;
  return query
    select pr.id,
           coalesce(pr.full_name, '')::text,
           coalesce(pr.phone, '')::text,
           coalesce(pr.email, '')::text,
           public.is_blocked(pr.id)
      from public.profiles pr
     where not exists (select 1 from public.professionals p where p.id = pr.id)
       and not exists (select 1 from public.admins a where a.user_id = pr.id)
     order by pr.full_name;
end;
$$;
revoke all on function public.admin_list_clients()
  from public, anon, authenticated;
grant execute on function public.admin_list_clients() to authenticated;

create or replace function public.admin_list_suspended()
returns table (user_id uuid)
language plpgsql
stable
security definer
set search_path = public, pg_temp
as $$
begin
  if not public.is_admin() then
    raise exception 'admin_list_suspended: caller is not an administrator'
      using errcode = '42501';
  end if;
  return query select b.user_id from public.user_blocks b where b.suspended;
end;
$$;
revoke all on function public.admin_list_suspended()
  from public, anon, authenticated;
grant execute on function public.admin_list_suspended() to authenticated;

-- Suspended professionals also disappear from the public list.
create or replace function public.list_approved_professionals()
returns table (
  id              uuid,
  name            text,
  phone           text,
  email           text,
  specialty       text,
  bio             text,
  category_id     text,
  service_ids     jsonb,
  work_images     jsonb,
  zones           jsonb,
  pricing_type    text,
  price_from      numeric,
  badges          jsonb,
  is_verified     boolean,
  status          text,
  created_at      timestamptz,
  rating          numeric,
  review_count    integer
)
language sql
stable
security definer
set search_path = public, pg_temp
as $$
  select
    p.id,
    coalesce(pr.full_name, '')::text          as name,
    case when a.is_admin or p.id = auth.uid()
         then coalesce(pr.phone, '') else '' end::text as phone,
    case when a.is_admin or p.id = auth.uid()
         then coalesce(pr.email, '') else '' end::text as email,
    coalesce(p.specialty, '')::text           as specialty,
    coalesce(p.bio, '')::text                 as bio,
    p.category_id,
    p.service_ids,
    p.work_images,
    p.zones,
    p.pricing_type,
    p.price_from,
    p.badges,
    p.is_verified,
    p.status,
    p.created_at,
    coalesce(
      (select avg(o.rating)
         from public.orders o
        where o.pro_id = p.id
          and o.status = 'completed'
          and o.rating is not null),
      0.0
    )::numeric(3,2) as rating,
    coalesce(
      (select count(*)
         from public.orders o
        where o.pro_id = p.id
          and o.status = 'completed'
          and o.rating is not null),
      0
    )::integer as review_count
  from public.professionals p
  join public.profiles pr on pr.id = p.id
  cross join (select public.is_admin() as is_admin) a
  where p.status = 'approved' and p.is_verified = true
    and not exists (select 1 from public.user_blocks b
                     where b.user_id = p.id and b.suspended)
  order by p.created_at desc;
$$;

-- -- 5. Account deletion --------------------------------------------------------
-- Files are removed by the app through the Storage API (SQL cannot delete
-- them), then delete_my_account() removes the auth user; every row cascades.
create or replace function public.my_storage_objects()
returns table (bucket_id text, name text)
language sql
stable
security definer
set search_path = public, pg_temp
as $$
  select o.bucket_id, o.name from storage.objects o
   where o.owner_id = auth.uid()::text;
$$;
revoke all on function public.my_storage_objects()
  from public, anon, authenticated;
grant execute on function public.my_storage_objects() to authenticated;

drop policy if exists own_objects_select on storage.objects;
create policy own_objects_select on storage.objects
  for select to authenticated using (owner_id = auth.uid()::text);
drop policy if exists own_objects_delete on storage.objects;
create policy own_objects_delete on storage.objects
  for delete to authenticated using (owner_id = auth.uid()::text);

create or replace function public.delete_my_account()
returns void
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_uid uuid := auth.uid();
begin
  if v_uid is null then
    raise exception 'delete_my_account: no session' using errcode = '42501';
  end if;
  if public.is_admin() then
    raise exception 'delete_my_account: an administrator cannot self-delete'
      using errcode = '42501';
  end if;
  delete from auth.users where id = v_uid;
end;
$$;
revoke all on function public.delete_my_account()
  from public, anon, authenticated;
grant execute on function public.delete_my_account() to authenticated;

commit;
