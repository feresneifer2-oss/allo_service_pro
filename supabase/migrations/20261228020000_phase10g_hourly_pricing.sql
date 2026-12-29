-- ============================================================================
-- PHASE 10G - HOURLY PRICING
-- ============================================================================
-- The app offers "fixed", "hourly" and "quote", but the server only knew
-- "fixed" and "quote": a professional who chose an hourly price could not
-- register. The rule is now kept in ONE place, the table constraint;
-- pro_update_profile() no longer repeats it.
--
-- APPLY: supabase db push | SQL editor (idempotent).
-- ============================================================================

begin;

alter table public.professionals
  drop constraint if exists professionals_pricing_type_allowlist;
alter table public.professionals
  add constraint professionals_pricing_type_allowlist
  check (pricing_type is null or pricing_type in ('fixed', 'hourly', 'quote'));

create or replace function public.pro_update_profile(
  p_specialty text default null,
  p_bio text default null,
  p_pricing_type text default null,
  p_price_from numeric default null,
  p_work_images jsonb default null,
  p_zones jsonb default null,
  p_category_id text default null,
  p_service_ids jsonb default null
)
returns table (updated_id uuid)
language plpgsql volatile security definer
set search_path = public, pg_temp
as $$
declare
  v_uid uuid := auth.uid();
begin
  if v_uid is null then
    raise exception 'pro_update_profile: no authenticated identity'
      using errcode = '42501';
  end if;

  if not exists (select 1 from public.professionals where id = v_uid) then
    raise exception 'pro_update_profile: no professionals row for %', v_uid
      using errcode = '23503';
  end if;

  if jsonb_typeof(p_work_images) <> 'array'
     or jsonb_typeof(p_zones) <> 'array'
     or jsonb_typeof(p_service_ids) <> 'array' then
    raise exception 'pro_update_profile: lists must be JSON arrays'
      using errcode = '22023';
  end if;

  -- NULL parameters keep the stored value.
  update public.professionals pr
  set specialty    = coalesce(p_specialty, pr.specialty),
      bio          = coalesce(p_bio, pr.bio),
      pricing_type = coalesce(p_pricing_type, pr.pricing_type),
      price_from   = coalesce(p_price_from, pr.price_from),
      work_images  = coalesce(p_work_images, pr.work_images),
      zones        = coalesce(p_zones, pr.zones),
      category_id  = coalesce(p_category_id, pr.category_id),
      service_ids  = coalesce(p_service_ids, pr.service_ids)
  where pr.id = v_uid;

  return query select v_uid;
end;
$$;

commit;
