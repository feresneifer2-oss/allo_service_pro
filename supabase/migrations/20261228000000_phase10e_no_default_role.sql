-- ============================================================================
-- PHASE 10E - A NEW ACCOUNT HAS NO ROLE UNTIL ITS OWNER CHOOSES ONE
-- ============================================================================
-- profiles.role defaulted to 'client'. The app creates the row without a role
-- (the person has not chosen yet), so everyone became a client at once and the
-- "client or professional" page was skipped: no professional could sign up.
-- NULL is already accepted by the check constraint.
--
-- APPLY: supabase db push | SQL editor (idempotent).
-- ============================================================================

alter table public.profiles alter column role drop default;
