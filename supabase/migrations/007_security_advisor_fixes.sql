-- ============================================================
-- 007_security_advisor_fixes.sql
-- Fix Supabase Security Advisor warnings:
--   1. Set search_path on all functions (prevents search-path injection)
--   2. Revoke anon execution of SECURITY DEFINER function is_admin()
-- ============================================================

-- ============================================================
-- 1. update_updated_at() — set search_path
-- ============================================================
CREATE OR REPLACE FUNCTION public.update_updated_at()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql SET search_path = '';

-- ============================================================
-- 2. is_admin() — set search_path + fully qualify table refs
-- ============================================================
CREATE OR REPLACE FUNCTION public.is_admin()
RETURNS BOOLEAN AS $$
BEGIN
    RETURN EXISTS (
        SELECT 1 FROM public.profiles
        WHERE id = auth.uid() AND role = 'admin'
    );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = '';

-- Revoke public/anon execution (anon inherits EXECUTE from the public role,
-- so we must revoke from public and explicitly grant to authenticated only)
REVOKE EXECUTE ON FUNCTION public.is_admin() FROM public;
REVOKE EXECUTE ON FUNCTION public.is_admin() FROM anon;
GRANT EXECUTE ON FUNCTION public.is_admin() TO authenticated;

-- ============================================================
-- 3. get_upcoming_birthdays() — set search_path + qualify refs
-- ============================================================
CREATE OR REPLACE FUNCTION public.get_upcoming_birthdays(within_days int DEFAULT 7)
RETURNS SETOF public.members
LANGUAGE sql STABLE
SET search_path = ''
AS $$
  WITH member_next_birthday AS (
    SELECT
      *,
      CASE
        WHEN (date_of_birth + make_interval(years => (EXTRACT(YEAR FROM CURRENT_DATE) - EXTRACT(YEAR FROM date_of_birth))::int))::date >= CURRENT_DATE
        THEN (date_of_birth + make_interval(years => (EXTRACT(YEAR FROM CURRENT_DATE) - EXTRACT(YEAR FROM date_of_birth))::int))::date
        ELSE (date_of_birth + make_interval(years => (EXTRACT(YEAR FROM CURRENT_DATE) - EXTRACT(YEAR FROM date_of_birth) + 1)::int))::date
      END AS next_birthday
    FROM public.members
    WHERE is_active = true
      AND date_of_birth IS NOT NULL
  )
  SELECT
    id, name, photo_url, photo_storage_path, mobile, email, address,
    date_of_birth, wedding_anniversary, role, join_date, notes, tags,
    is_active, auth_user_id, created_at, updated_at
  FROM member_next_birthday
  WHERE next_birthday BETWEEN CURRENT_DATE AND (CURRENT_DATE + within_days)
  ORDER BY next_birthday ASC;
$$;

-- ============================================================
-- 4. get_upcoming_anniversaries() — set search_path + qualify refs
-- ============================================================
CREATE OR REPLACE FUNCTION public.get_upcoming_anniversaries(within_days int DEFAULT 7)
RETURNS SETOF public.members
LANGUAGE sql STABLE
SET search_path = ''
AS $$
  WITH member_next_anniversary AS (
    SELECT
      *,
      CASE
        WHEN (wedding_anniversary + make_interval(years => (EXTRACT(YEAR FROM CURRENT_DATE) - EXTRACT(YEAR FROM wedding_anniversary))::int))::date >= CURRENT_DATE
        THEN (wedding_anniversary + make_interval(years => (EXTRACT(YEAR FROM CURRENT_DATE) - EXTRACT(YEAR FROM wedding_anniversary))::int))::date
        ELSE (wedding_anniversary + make_interval(years => (EXTRACT(YEAR FROM CURRENT_DATE) - EXTRACT(YEAR FROM wedding_anniversary) + 1)::int))::date
      END AS next_anniversary
    FROM public.members
    WHERE is_active = true
      AND wedding_anniversary IS NOT NULL
  )
  SELECT
    id, name, photo_url, photo_storage_path, mobile, email, address,
    date_of_birth, wedding_anniversary, role, join_date, notes, tags,
    is_active, auth_user_id, created_at, updated_at
  FROM member_next_anniversary
  WHERE next_anniversary BETWEEN CURRENT_DATE AND (CURRENT_DATE + within_days)
  ORDER BY next_anniversary ASC;
$$;

-- ============================================================
-- 5. get_dashboard_stats() — set search_path + qualify refs
-- ============================================================
CREATE OR REPLACE FUNCTION public.get_dashboard_stats()
RETURNS json
LANGUAGE sql STABLE
SET search_path = ''
AS $$
  SELECT json_build_object(
    'member_count',       (SELECT count(*) FROM public.members WHERE is_active = true),
    'donor_count',        (SELECT count(*) FROM public.donors),
    'active_project_count', (SELECT count(*) FROM public.projects WHERE status = 'active'),
    'this_month_events',  (SELECT count(*) FROM public.events
                           WHERE event_date >= date_trunc('month', CURRENT_DATE)
                             AND event_date < (date_trunc('month', CURRENT_DATE) + INTERVAL '1 month')),
    'total_donations',    (SELECT coalesce(sum(amount), 0)
                           FROM public.donations
                           WHERE donation_type = 'cash')
  );
$$;
