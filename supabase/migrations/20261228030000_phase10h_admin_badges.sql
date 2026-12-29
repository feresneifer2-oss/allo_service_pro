-- ============================================================================
-- PHASE 10H - BADGES GIVEN BY THE ADMINISTRATOR
-- ============================================================================
-- The badges were kept on the administrator's own phone: no client ever saw
-- them. The column already exists and list_approved_professionals() already
-- returns it; only the way to write it was missing.
--
-- APPLY: supabase db push | SQL editor (idempotent).
-- ============================================================================

begin;

create or replace function public.admin_set_badges(
  p_pro_id uuid,
  p_badges text[]
)
returns void
language plpgsql
security definer
set search_path = public, pg_temp
as $$
begin
  if not public.is_admin() then
    raise exception 'admin_set_badges: caller is not an administrator'
      using errcode = '42501';
  end if;
  update public.professionals
     set badges = to_jsonb(coalesce(p_badges, '{}'))
   where id = p_pro_id;
  if not found then
    raise exception 'admin_set_badges: no professional %', p_pro_id
      using errcode = '23503';
  end if;
end;
$$;

revoke all on function public.admin_set_badges(uuid, text[])
  from public, anon, authenticated;
grant execute on function public.admin_set_badges(uuid, text[])
  to authenticated;

commit;
