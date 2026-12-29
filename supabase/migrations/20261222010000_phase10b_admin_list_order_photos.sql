-- ============================================================================
-- PHASE 10B — ADMIN REVIEW LIST + ORDER PHOTOS
-- ============================================================================
--   1. admin_list_professionals(): until now the app only downloaded APPROVED
--      pros, so a pending dossier was visible solely on the phone that
--      created it. This admin-only RPC returns every dossier.
--   2. orders.photo_paths: photos are uploaded to the private `chat-media`
--      bucket under <order id>/..., whose policy needs the order to exist
--      first. The client therefore attaches the paths right AFTER the INSERT.
--
-- Requires Phase 10A. APPLY: supabase db push | SQL editor (idempotent).
-- ============================================================================

begin;

-- -- 1. Admin list -------------------------------------------------------------
create or replace function public.admin_list_professionals()
returns table (
  id               uuid,
  name             text,
  phone            text,
  email            text,
  specialty        text,
  bio              text,
  category_id      text,
  service_ids      jsonb,
  work_images      jsonb,
  zones            jsonb,
  pricing_type     text,
  price_from       numeric,
  badges           jsonb,
  status           text,
  rejection_reason text,
  proof_path       text,
  selfie_path      text,
  tokens           integer,
  paid_until       timestamptz,
  created_at       timestamptz
)
language plpgsql
stable
security definer
set search_path = public, pg_temp
as $$
begin
  if not public.is_admin() then
    raise exception
      'admin_list_professionals: caller is not an administrator'
      using errcode = '42501';
  end if;

  return query
    select
      p.id,
      coalesce(pr.full_name, '')::text,
      coalesce(pr.phone, '')::text,
      coalesce(pr.email, '')::text,
      coalesce(p.specialty, '')::text,
      coalesce(p.bio, '')::text,
      p.category_id,
      p.service_ids,
      p.work_images,
      p.zones,
      p.pricing_type,
      p.price_from,
      p.badges,
      p.status,
      p.rejection_reason,
      p.proof_path,
      p.selfie_path,
      p.tokens,
      p.paid_until,
      p.created_at
    from public.professionals p
    left join public.profiles pr on pr.id = p.id
    order by p.created_at desc;
end;
$$;

comment on function public.admin_list_professionals() is
  'Admin-only (public.is_admin()): every professionals dossier, whatever its '
  'status, joined with its profile. SECURITY DEFINER, STABLE.';

revoke all on function public.admin_list_professionals()
  from public, anon, authenticated;
grant execute on function public.admin_list_professionals() to authenticated;

-- -- 2. Order photos -----------------------------------------------------------
grant update (photo_paths) on public.orders to authenticated;

create or replace function public.orders_guard_photos()
returns trigger
language plpgsql
security invoker
set search_path = public, pg_temp
as $$
begin
  if current_user not in ('authenticated', 'anon') then
    return new;
  end if;
  if auth.uid() is distinct from old.client_id then
    raise exception 'orders: only the client can attach photos'
      using errcode = '42501';
  end if;
  if old.status not in ('pending', 'accepted') then
    raise exception 'orders: photos can no longer be changed'
      using errcode = '42501';
  end if;
  if exists (
    select 1
    from jsonb_array_elements(new.photo_paths) e
    where jsonb_typeof(e) <> 'string'
       or not starts_with(e #>> '{}', old.id::text || '/')
  ) then
    raise exception 'orders: photo paths must live under the order folder'
      using errcode = '42501';
  end if;
  return new;
end;
$$;

comment on function public.orders_guard_photos() is
  'Direct API UPDATE of photo_paths: client only, while pending/accepted, '
  'and only paths stored under <order id>/.';

drop trigger if exists orders_guard_photos_trg on public.orders;
create trigger orders_guard_photos_trg
before update on public.orders
for each row
when (new.photo_paths is distinct from old.photo_paths)
execute function public.orders_guard_photos();

commit;
