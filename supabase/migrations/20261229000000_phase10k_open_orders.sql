-- ============================================================================
-- PHASE 10K - OPEN ORDERS: THE FIRST PROFESSIONAL WHO ACCEPTS GETS IT
-- ============================================================================
-- The client names a service, a governorate and a time, not a professional.
-- Every approved professional of that service and governorate is offered the
-- order; the first who accepts becomes its professional, and it closes for the
-- others.
--
--   orders.pro_id   empty while nobody accepted. Once taken the order is an
--                   ordinary one: chat, steps, refund and review are unchanged.
--   order_offers    one row per professional reached. pro_open_orders() adds
--                   the job itself, WITHOUT the address and the client's name:
--                   those come with the acceptance, which costs the usual fee.
--
-- Requires Phase 10A-10J.
-- APPLY: supabase db push | SQL editor (idempotent, no row is modified).
-- ============================================================================

begin;

-- -- 1. An order without a professional ----------------------------------------
alter table public.orders
  add column if not exists governorate text,
  add column if not exists service_id  text;
alter table public.orders alter column pro_id drop not null;

alter table public.orders drop constraint if exists orders_open_shape;
alter table public.orders add constraint orders_open_shape check (
  pro_id is not null
  or (governorate is not null and service_id is not null
      and status in ('pending', 'cancelled'))
);

create index if not exists orders_open_idx
  on public.orders (scheduled_at) where pro_id is null and status = 'pending';

-- A direct INSERT still names its professional: only create_open_order() below
-- may leave it empty.
drop policy if exists orders_insert_own on public.orders;
create policy orders_insert_own on public.orders
  for insert to authenticated
  with check (client_id = auth.uid() and pro_id is not null);

-- -- 2. Who was reached --------------------------------------------------------
create table if not exists public.order_offers (
  order_id   uuid not null references public.orders (id) on delete cascade,
  pro_id     uuid not null references public.professionals (id) on delete cascade,
  -- dismissed: this professional is not interested; closed: taken or cancelled
  state      text not null default 'open'
             check (state in ('open', 'dismissed', 'closed')),
  updated_at timestamptz not null default now(),
  primary key (order_id, pro_id)
);
create index if not exists order_offers_pro_idx
  on public.order_offers (pro_id, state);

alter table public.order_offers enable row level security;
revoke all on public.order_offers from anon, authenticated;
grant select on public.order_offers to authenticated;

drop policy if exists order_offers_select_own on public.order_offers;
create policy order_offers_select_own on public.order_offers
  for select to authenticated using (pro_id = auth.uid());

-- Live: an offer appears, and disappears, without a refresh.
do $$
begin
  if not exists (select 1 from pg_publication_tables
                  where pubname = 'supabase_realtime' and schemaname = 'public'
                    and tablename = 'order_offers') then
    alter publication supabase_realtime add table public.order_offers;
  end if;
end $$;

-- Internal: does this professional do this service in this governorate?
create or replace function public.matches_open_order(
  p_pro_id      uuid,
  p_service_id  text,
  p_governorate text
)
returns boolean
language sql
stable
security definer
set search_path = public, pg_temp
as $$
  select exists (
    select 1 from public.professionals p
     where p.id = p_pro_id
       and p.status = 'approved' and p.is_verified
       and p.service_ids ? p_service_id
       and p.zones ? p_governorate
       and not exists (select 1 from public.user_blocks b
                        where b.user_id = p.id and b.suspended));
$$;
revoke all on function public.matches_open_order(uuid, text, text)
  from public, anon, authenticated;

-- Internal: a professional is available until they say otherwise.
create or replace function public.is_pro_available(p_pro_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public, pg_temp
as $$
  select coalesce((select a.is_available from public.pro_availability a
                    where a.pro_id = p_pro_id), true);
$$;
revoke all on function public.is_pro_available(uuid)
  from public, anon, authenticated;

-- -- 3. The client sends the order ---------------------------------------------
-- Returns how many professionals received it right now. 0 means they are all
-- unavailable: they get it when they come back (pro_open_orders).
create or replace function public.create_open_order(
  p_id               uuid,
  p_service_id       text,
  p_service_title_fr text,
  p_service_title_ar text,
  p_governorate      text,
  p_scheduled_at     timestamptz,
  p_address          text,
  p_description      text default ''
)
returns integer
language plpgsql
volatile
security definer
set search_path = public, pg_temp
as $$
declare
  v_uid     uuid := auth.uid();
  v_reached integer;
begin
  if v_uid is null then
    raise exception 'create_open_order: no session' using errcode = '42501';
  end if;

  -- Sent twice because the first answer got lost: nothing new to create.
  if exists (select 1 from public.orders
              where id = p_id and client_id = v_uid) then
    select count(*) into v_reached
      from public.order_offers where order_id = p_id;
    return v_reached;
  end if;

  if p_scheduled_at <= now() or btrim(coalesce(p_address, '')) = '' then
    raise exception 'create_open_order: a future time and an address are needed'
      using errcode = '22023';
  end if;

  -- Each one rings many phones: nobody can flood a whole governorate.
  if (select count(*) from public.orders
       where client_id = v_uid and pro_id is null and status = 'pending'
         and scheduled_at > now()) >= 3 then
    raise exception 'too_many_open_orders' using errcode = 'P0001';
  end if;

  if not exists (
    select 1 from public.professionals p
     where p.service_ids ? p_service_id and p.id <> v_uid
       and public.matches_open_order(p.id, p_service_id, p_governorate)) then
    raise exception 'no_professional' using errcode = 'P0001';
  end if;

  insert into public.orders
    (id, client_id, client_name, status, service_id, service_title_fr,
     service_title_ar, governorate, scheduled_at, address, description)
  select p_id, v_uid, coalesce(pr.full_name, ''), 'pending', p_service_id,
         p_service_title_fr, p_service_title_ar, p_governorate,
         p_scheduled_at, btrim(p_address), coalesce(p_description, '')
    from public.profiles pr where pr.id = v_uid;

  insert into public.order_offers (order_id, pro_id)
  select p_id, p.id from public.professionals p
   where p.service_ids ? p_service_id and p.id <> v_uid
     and public.matches_open_order(p.id, p_service_id, p_governorate)
     and public.is_pro_available(p.id);
  get diagnostics v_reached = row_count;
  return v_reached;
end;
$$;
revoke all on function public.create_open_order(
  uuid, text, text, text, text, timestamptz, text, text)
  from public, anon, authenticated;
grant execute on function public.create_open_order(
  uuid, text, text, text, text, timestamptz, text, text)
  to authenticated;

-- -- 4. The professional: see, ignore, take ------------------------------------
create or replace function public.pro_open_orders()
returns table (
  id               uuid,
  service_id       text,
  service_title_fr text,
  service_title_ar text,
  governorate      text,
  scheduled_at     timestamptz,
  description      text,
  photo_paths      jsonb,
  created_at       timestamptz
)
language sql
volatile
security definer
set search_path = public, pg_temp
as $$
  -- Also reaches whoever was unavailable, or not approved yet, at that time.
  insert into public.order_offers (order_id, pro_id)
  select o.id, auth.uid() from public.orders o
   where o.pro_id is null and o.status = 'pending' and o.scheduled_at > now()
     and o.client_id <> auth.uid()
     and public.is_pro_available(auth.uid())
     and public.matches_open_order(auth.uid(), o.service_id, o.governorate)
  on conflict do nothing;

  select o.id, o.service_id, o.service_title_fr, o.service_title_ar,
         o.governorate, o.scheduled_at, o.description, o.photo_paths,
         o.created_at
    from public.order_offers f
    join public.orders o on o.id = f.order_id
   where f.pro_id = auth.uid() and f.state = 'open'
     and o.pro_id is null and o.status = 'pending' and o.scheduled_at > now()
     and public.is_pro_available(auth.uid())
     and public.matches_open_order(auth.uid(), o.service_id, o.governorate)
   order by o.scheduled_at;
$$;
revoke all on function public.pro_open_orders()
  from public, anon, authenticated;
grant execute on function public.pro_open_orders() to authenticated;

create or replace function public.pro_dismiss_open_order(p_order_id uuid)
returns void
language sql
volatile
security definer
set search_path = public, pg_temp
as $$
  update public.order_offers set state = 'dismissed', updated_at = now()
   where order_id = p_order_id and pro_id = auth.uid() and state = 'open';
$$;
revoke all on function public.pro_dismiss_open_order(uuid)
  from public, anon, authenticated;
grant execute on function public.pro_dismiss_open_order(uuid) to authenticated;

-- Same fee and same answer (the new balance) as pro_accept_order().
create or replace function public.pro_take_open_order(p_order_id uuid)
returns integer
language plpgsql
volatile
security definer
set search_path = public, pg_temp
as $$
declare
  v_uid     uuid := auth.uid();
  v_order   public.orders%rowtype;
  v_paid    boolean;
  v_balance integer;
begin
  if v_uid is null then
    raise exception 'pro_take_open_order: no session' using errcode = '42501';
  end if;

  -- The lock decides who is first: a second professional waits on this line,
  -- then reads the order as already taken.
  select * into v_order from public.orders where id = p_order_id for update;

  select coalesce(p.paid_until > now(), false), p.tokens
    into v_paid, v_balance
    from public.professionals p where p.id = v_uid;

  if v_order.pro_id = v_uid then
    return v_balance;  -- the first answer got lost
  end if;
  if v_order.id is null or v_order.pro_id is not null
     or v_order.status <> 'pending' or v_order.scheduled_at <= now() then
    raise exception 'order_taken' using errcode = 'P0001';
  end if;
  if not public.matches_open_order(
       v_uid, v_order.service_id, v_order.governorate) then
    raise exception 'pro_take_open_order: not offered to this professional'
      using errcode = '42501';
  end if;

  if not v_paid then
    update public.professionals set tokens = tokens - 10
     where id = v_uid and tokens >= 10
    returning tokens into v_balance;
    if not found then
      raise exception 'insufficient_tokens' using errcode = 'P0001';
    end if;
    insert into public.token_transactions (pro_id, order_id, delta, kind)
    values (v_uid, p_order_id, -10, 'accept_fee');
  end if;

  update public.orders
     set pro_id   = v_uid,
         pro_name = (select pr.full_name from public.profiles pr
                      where pr.id = v_uid),
         status   = 'accepted'
   where id = p_order_id;
  return v_balance;
end;
$$;
revoke all on function public.pro_take_open_order(uuid)
  from public, anon, authenticated;
grant execute on function public.pro_take_open_order(uuid) to authenticated;

-- -- 5. Offers follow their order ----------------------------------------------
-- Taken or cancelled: closed for everybody. Photos added: the phones that show
-- the offer read it again.
create or replace function public.orders_refresh_offers()
returns trigger
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
  update public.order_offers
     set state = case when new.pro_id is null and new.status = 'pending'
                      then state else 'closed' end,
         updated_at = now()
   where order_id = new.id;
  return null;
end;
$$;
revoke all on function public.orders_refresh_offers()
  from public, anon, authenticated;

drop trigger if exists orders_refresh_offers_trg on public.orders;
create trigger orders_refresh_offers_trg
after update of pro_id, status, photo_paths on public.orders
for each row
when (old.pro_id is null)
execute function public.orders_refresh_offers();

-- A professional looks at the photos before accepting, while it is offered.
drop policy if exists chat_media_offer_select on storage.objects;
create policy chat_media_offer_select on storage.objects
  for select to authenticated
  using (
    bucket_id = 'chat-media'
    and exists (
      select 1 from public.order_offers f
       where f.order_id::text = (storage.foldername(name))[1]
         and f.pro_id = auth.uid() and f.state = 'open')
  );

-- Used by the push function, with the client's own rights.
create or replace function public.open_order_recipients(p_order_id uuid)
returns setof uuid
language sql
stable
security definer
set search_path = public, pg_temp
as $$
  select f.pro_id from public.order_offers f
    join public.orders o on o.id = f.order_id
   where f.order_id = p_order_id and f.state = 'open'
     and o.client_id = auth.uid() and o.pro_id is null and o.status = 'pending';
$$;
revoke all on function public.open_order_recipients(uuid)
  from public, anon, authenticated;
grant execute on function public.open_order_recipients(uuid) to authenticated;

commit;
