-- ============================================================================
-- PHASE 10D - CLIENTS CAN SEE THE WORK GALLERY OF AN APPROVED PROFESSIONAL
-- ============================================================================
-- Work photos live in the PRIVATE `documents` bucket, next to the identity
-- papers, readable only by their owner and administrators: clients saw empty
-- tiles. Only files that are (1) uploaded as `work_*`, (2) listed in the
-- professional's own gallery and (3) owned by an approved, non-suspended
-- professional become readable. Proofs and selfies stay private.
--
-- Requires Phase 10C. APPLY: supabase db push | SQL editor (idempotent).
-- ============================================================================

begin;

create or replace function public.is_public_work_photo(p_name text)
returns boolean
language sql
stable
security definer
set search_path = public, pg_temp
as $$
  select starts_with(split_part(p_name, '/', 2), 'work_')
     and exists (
       select 1 from public.professionals p
        where p.id::text = split_part(p_name, '/', 1)
          and p.status = 'approved' and p.is_verified
          and p.work_images ? p_name
          and not exists (select 1 from public.user_blocks b
                           where b.user_id = p.id and b.suspended));
$$;
revoke all on function public.is_public_work_photo(text)
  from public, anon, authenticated;
grant execute on function public.is_public_work_photo(text) to authenticated;

drop policy if exists documents_public_work_select on storage.objects;
create policy documents_public_work_select on storage.objects
  for select to authenticated
  using (bucket_id = 'documents' and public.is_public_work_photo(name));

commit;
