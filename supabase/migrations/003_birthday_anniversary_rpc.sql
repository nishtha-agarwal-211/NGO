-- Migration: Server-side birthday and anniversary filtering
-- Replaces client-side Dart filtering with efficient Postgres queries
-- using accurate year-interval arithmetic.

-- Get active members whose birthday falls within the next N days.
CREATE OR REPLACE FUNCTION get_upcoming_birthdays(within_days int DEFAULT 7)
RETURNS SETOF members
LANGUAGE sql STABLE
AS $$
  WITH member_next_birthday AS (
    SELECT
      *,
      CASE
        WHEN (date_of_birth + make_interval(years => (EXTRACT(YEAR FROM CURRENT_DATE) - EXTRACT(YEAR FROM date_of_birth))::int))::date >= CURRENT_DATE
        THEN (date_of_birth + make_interval(years => (EXTRACT(YEAR FROM CURRENT_DATE) - EXTRACT(YEAR FROM date_of_birth))::int))::date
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

-- Get active members whose wedding anniversary falls within the next N days.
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
