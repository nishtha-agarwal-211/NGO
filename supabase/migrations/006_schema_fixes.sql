-- ============================================================
-- 006_schema_fixes.sql
-- 1. Add recurrence_end_time to projects table
-- 2. Add event_end_time to events table
-- 3. Fix birthday and anniversary RPC functions with accurate leap-year handling
-- 4. Fix get_dashboard_stats RPC this_month_events range
-- ============================================================

-- 1. Add recurrence_end_time to projects table
ALTER TABLE projects
  ADD COLUMN IF NOT EXISTS recurrence_end_time TIME;

-- 2. Add event_end_time to events table
ALTER TABLE events
  ADD COLUMN IF NOT EXISTS event_end_time TIME;

-- 3. Server-side birthday filtering with accurate date math
CREATE OR REPLACE FUNCTION get_upcoming_birthdays(within_days int DEFAULT 7)
RETURNS SETOF members
LANGUAGE sql STABLE
AS $$
  WITH member_next_birthday AS (
    SELECT
      *,
      CASE
        -- If birthday in current year is today or in the future
        WHEN (date_of_birth + make_interval(years => (EXTRACT(YEAR FROM CURRENT_DATE) - EXTRACT(YEAR FROM date_of_birth))::int))::date >= CURRENT_DATE
        THEN (date_of_birth + make_interval(years => (EXTRACT(YEAR FROM CURRENT_DATE) - EXTRACT(YEAR FROM date_of_birth))::int))::date
        -- If birthday in current year has already passed, use next year
        ELSE (date_of_birth + make_interval(years => (EXTRACT(YEAR FROM CURRENT_DATE) - EXTRACT(YEAR FROM date_of_birth) + 1)::int))::date
      END AS next_birthday
    FROM members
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

-- Server-side anniversary filtering with accurate date math
CREATE OR REPLACE FUNCTION get_upcoming_anniversaries(within_days int DEFAULT 7)
RETURNS SETOF members
LANGUAGE sql STABLE
AS $$
  WITH member_next_anniversary AS (
    SELECT
      *,
      CASE
        WHEN (wedding_anniversary + make_interval(years => (EXTRACT(YEAR FROM CURRENT_DATE) - EXTRACT(YEAR FROM wedding_anniversary))::int))::date >= CURRENT_DATE
        THEN (wedding_anniversary + make_interval(years => (EXTRACT(YEAR FROM CURRENT_DATE) - EXTRACT(YEAR FROM wedding_anniversary))::int))::date
        ELSE (wedding_anniversary + make_interval(years => (EXTRACT(YEAR FROM CURRENT_DATE) - EXTRACT(YEAR FROM wedding_anniversary) + 1)::int))::date
      END AS next_anniversary
    FROM members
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

-- 4. Consolidated dashboard statistics RPC with proper calendar month filter
CREATE OR REPLACE FUNCTION get_dashboard_stats()
RETURNS json
LANGUAGE sql STABLE
AS $$
  SELECT json_build_object(
    'member_count',       (SELECT count(*) FROM members WHERE is_active = true),
    'donor_count',        (SELECT count(*) FROM donors),
    'active_project_count', (SELECT count(*) FROM projects WHERE status = 'active'),
    'this_month_events',  (SELECT count(*) FROM events
                           WHERE event_date >= date_trunc('month', CURRENT_DATE)
                             AND event_date < (date_trunc('month', CURRENT_DATE) + INTERVAL '1 month')),
    'total_donations',    (SELECT coalesce(sum(amount), 0)
                           FROM donations
                           WHERE donation_type = 'cash')
  );
$$;
