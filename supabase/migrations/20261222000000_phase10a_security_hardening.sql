-- ============================================================================
-- PHASE 10A — SECURITY HARDENING (professionals + orders + contact data)
-- ============================================================================
-- Closes three holes that were reachable with a normal signed-in account:
--
--   1. SELF-APPROVAL. professionals_insert_own_row (Phase 3P) only checked
--      auth.uid() = id, so a user could INSERT their own row already
--      approved, with any token balance and any paid_until.
--   2. ORDER TAMPERING. The Phase 3R grants let either participant write
--      status / rating directly: a pro could accept without paying the
--      10-token fee and rate themselves; a client could INSERT an order that
--      was already completed and rated.
--   3. DATA EXPOSURE. professionals_select_approved (Phase 4C) opened EVERY
--      column of approved rows (tokens, paid_until, proof_path...), and
--      list_approved_professionals() returned phone + email to everybody.
--
-- HOW THE GUARDS TELL A CLIENT FROM A TRUSTED RPC: the trigger functions are
-- SECURITY INVOKER, so current_user is `authenticated` / `anon` for a direct
-- API write, and the function OWNER inside the SECURITY DEFINER RPCs
-- (pro_accept_order, admin_*, ...). Trusted paths are therefore untouched.
--
-- APPLY: supabase db push  |  SQL editor (idempotent, no data is modified).
-- ============================================================================

begin;

-- -- 1. professionals: server-owned columns -----------------------------------
create or replace function public.professionals_guard_server_columns()
returns trigger
language plpgsql
security invoker
set search_path = public, pg_temp
as $$
begin
  if current_user not in ('authenticated', 'anon') then
    return new;
  end if;

  if tg_op = 'INSERT' then
    -- A self-registration ALWAYS starts as a blank, unreviewed dossier.
    new.status           := 'pending';
    new.is_verified      := false;
    new.approved_at      := null;
    new.rejection_reason := null;
    new.tokens           := 0;
    new.paid_until       := null;
    new.badges           := '[]'::jsonb;
  else
    -- Defence in depth: there is no UPDATE policy today; if one is ever
    -- added, these columns still cannot be moved by a direct write.
    new.status           := old.status;
    new.is_verified      := old.is_verified;
    new.approved_at      := old.approved_at;
    new.rejection_reason := old.rejection_reason;
    new.tokens           := old.tokens;
    new.paid_until       := old.paid_until;
    new.badges           := old.badges;
  end if;
  return new;
end;
$$;

comment on function public.professionals_guard_server_columns() is
  'Direct API writes can never set status / is_verified / approved_at / '
  'rejection_reason / tokens / paid_until / badges. SECURITY DEFINER RPCs '
  'are unaffected.';

drop trigger if exists professionals_guard_server_columns_trg
  on public.professionals;
create trigger professionals_guard_server_columns_trg
before insert or update on public.professionals
for each row
execute function public.professionals_guard_server_columns();

-- -- 2a. orders: a new order is always pending and unrated ---------------------
create or replace function public.orders_guard_insert()
returns trigger
language plpgsql
security invoker
set search_path = public, pg_temp
as $$
begin
  if current_user not in ('authenticated', 'anon') then
    return new;
  end if;

  if new.client_id = new.pro_id then
    raise exception 'orders: a professional cannot order from themselves'
      using errcode = '42501';
  end if;

  new.status         := 'pending';
  new.rating         := null;
  new.review_comment := null;
  return new;
end;
$$;

comment on function public.orders_guard_insert() is
  'Direct API INSERT: forces status=pending and no review; refuses '
  'self-orders (42501).';

drop trigger if exists orders_guard_insert_trg on public.orders;
create trigger orders_guard_insert_trg
before insert on public.orders
for each row
execute function public.orders_guard_insert();

-- -- 2b. orders: who may change what -------------------------------------------
--   client : cancel a live order; review it once it is completed
--   pro    : refuse while pending; move an ACCEPTED order forward; cancel it
--   accept : ONLY through pro_accept_order(), which charges the fee
-- Forward jumps (accepted -> completed) stay legal: the offline queue may
-- replay only the last state reached.
create or replace function public.orders_guard_update()
returns trigger
language plpgsql
security invoker
set search_path = public, pg_temp
as $$
declare
  v_uid  uuid := auth.uid();
  v_flow constant text[] :=
    array['accepted', 'en_route', 'arrived', 'in_progress', 'completed'];
  v_from integer;
  v_to   integer;
begin
  if current_user not in ('authenticated', 'anon') then
    return new;
  end if;

  if new.client_id is distinct from old.client_id
     or new.pro_id is distinct from old.pro_id then
    raise exception 'orders: participants cannot be changed'
      using errcode = '42501';
  end if;

  if new.rating is distinct from old.rating
     or new.review_comment is distinct from old.review_comment then
    if v_uid is distinct from old.client_id then
      raise exception 'orders: only the client can review an order'
        using errcode = '42501';
    end if;
    if old.status <> 'completed' then
      raise exception 'orders: only a completed order can be reviewed'
        using errcode = '42501';
    end if;
  end if;

  if new.status is distinct from old.status then
    if old.status in ('completed', 'cancelled', 'refused') then
      raise exception 'orders: status % is final', old.status
        using errcode = '42501';
    end if;

    if new.status = 'cancelled' then
      return new;  -- either participant may cancel a live order
    end if;

    if v_uid is distinct from old.pro_id then
      raise exception 'orders: the client can only cancel an order'
        using errcode = '42501';
    end if;

    if old.status = 'pending' then
      if new.status <> 'refused' then
        raise exception 'orders: use pro_accept_order() to accept an order'
          using errcode = '42501';
      end if;
    else
      v_from := array_position(v_flow, old.status);
      v_to   := array_position(v_flow, new.status);
      if v_from is null or v_to is null or v_to <= v_from then
        raise exception 'orders: transition % -> % is not allowed',
          old.status, new.status
          using errcode = '42501';
      end if;
    end if;
  end if;

  return new;
end;
$$;

comment on function public.orders_guard_update() is
  'Direct API UPDATE state machine for orders: acceptance only through '
  'pro_accept_order(), reviews only by the client on a completed order, '
  'final states stay final. Violations raise 42501.';

drop trigger if exists orders_guard_update_trg on public.orders;
create trigger orders_guard_update_trg
before update on public.orders
for each row
execute function public.orders_guard_update();

-- -- 3a. professionals: no more direct read of other people's rows -------------
-- The app reads other pros ONLY through list_approved_professionals(); every
-- direct SELECT (and the realtime channel) targets the caller's own row,
-- which professionals_select_own_row (Phase 3O) keeps covering.
drop policy if exists professionals_select_approved on public.professionals;

-- -- 3b. list_approved_professionals: contact details for admin / self only ----
-- Same signature and columns as Phase 4D; phone and email come back EMPTY for
-- everyone else (the Dart side already tolerates empty values).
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
  order by p.created_at desc;
$$;

comment on function public.list_approved_professionals() is
  'Returns APPROVED + VERIFIED professionals joined with profiles, with '
  'rating + review_count computed from public.orders. phone / email are '
  'filled only for an administrator or for the caller''s own row. '
  'Readable by any authenticated user. SECURITY DEFINER, STABLE.';

revoke all on function public.list_approved_professionals()
  from public, anon, authenticated;
grant execute on function public.list_approved_professionals()
  to authenticated;

commit;

-- -- 4. READ-ONLY AUDIT (run by hand) -------------------------------------------
-- -- 4a. Did anybody already use the self-approval hole? Approved rows the
-- --     admin RPC never credited. Check each one by hand: accounts approved
-- --     before Phase 3S (or from the dashboard) also show up here.
-- select p.id, p.status, p.tokens, p.paid_until, p.approved_at, p.created_at
--   from public.professionals p
--  where (p.status = 'approved' or p.is_verified or p.paid_until is not null)
--    and not exists (select 1 from public.token_transactions t
--                     where t.pro_id = p.id and t.kind = 'signup_grant');
--
-- -- 4b. Orders accepted with no fee recorded and no active subscription now:
-- select o.id, o.pro_id, o.status, o.rating, o.created_at
--   from public.orders o
--   join public.professionals p on p.id = o.pro_id
--  where o.status in ('accepted','en_route','arrived','in_progress','completed')
--    and (p.paid_until is null or p.paid_until < now())
--    and not exists (select 1 from public.token_transactions t
--                     where t.order_id = o.id and t.kind = 'accept_fee');
--
-- -- 4c. Remaining policies (professionals_select_approved must be gone, and no
-- --     unexpected permissive policy should be listed):
-- select tablename, policyname, cmd, qual, with_check from pg_policies
--  where schemaname = 'public' and tablename in ('professionals', 'orders');
