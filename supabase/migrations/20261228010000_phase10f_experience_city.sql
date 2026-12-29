-- ============================================================================
-- PHASE 10F - EXPERIENCE AND CITY OF A PROFESSIONAL
-- ============================================================================
-- Both were asked at registration but never sent: on every other phone the
-- profile showed "1 year" and only the governorate.
--
-- Requires Phase 10D. APPLY: supabase db push | SQL editor (idempotent).
-- ============================================================================

begin;

alter table public.professionals
  add column if not exists experience_years integer,
  add column if not exists city text;

alter table public.professionals
  drop constraint if exists professionals_experience_years_check;
alter table public.professionals
  add constraint professionals_experience_years_check
  check (experience_years is null or experience_years between 0 and 60);

-- The result columns change, so both functions are recreated.
drop function if exists public.list_approved_professionals();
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
  review_count    integer,
  experience_years integer,
  city            text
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
    )::integer as review_count,
    p.experience_years,
    p.city
  from public.professionals p
  join public.profiles pr on pr.id = p.id
  cross join (select public.is_admin() as is_admin) a
  where p.status = 'approved' and p.is_verified = true
    and not exists (select 1 from public.user_blocks b
                     where b.user_id = p.id and b.suspended)
  order by p.created_at desc;
$$;

revoke all on function public.list_approved_professionals()
  from public, anon, authenticated;
grant execute on function public.list_approved_professionals()
  to authenticated;

drop function if exists public.admin_list_professionals();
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
  created_at       timestamptz,
  experience_years integer,
  city             text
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
      p.created_at,
      p.experience_years,
      p.city
    from public.professionals p
    left join public.profiles pr on pr.id = p.id
    order by p.created_at desc;
end;
$$;

revoke all on function public.admin_list_professionals()
  from public, anon, authenticated;
grant execute on function public.admin_list_professionals() to authenticated;

commit;
