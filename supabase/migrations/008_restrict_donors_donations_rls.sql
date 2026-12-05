-- ============================================================
-- 008_restrict_donors_donations_rls.sql
-- Restrict donors and donations read access to admins only.
-- Members and volunteers should not see donor or donation info.
-- ============================================================

DROP POLICY IF EXISTS "Authenticated users can read donors" ON public.donors;
DROP POLICY IF EXISTS "Authenticated users can read donations" ON public.donations;
