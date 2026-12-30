-- ============================================================================
-- 005_viewer_member_details_and_celebrations.sql
-- Allow all signed-in members/volunteers (viewers) to view active members'
-- details and 7-day birthday/anniversary reminders (IST).
-- Admin-only internal notes remain hidden in the UI; donor/donation tables
-- remain strictly admin-only.
-- ============================================================================

-- 1. Allow authenticated users to SELECT active non-deleted members
DROP POLICY IF EXISTS member_select_linked_or_admin ON public.member;
CREATE POLICY member_select_linked_or_admin ON public.member
    FOR SELECT USING (
        public.is_admin()
        OR (id = public.current_member_id() AND deleted_at IS NULL)
        OR (auth.uid() IS NOT NULL AND is_active = TRUE AND deleted_at IS NULL)
    );

-- 2. Update get_viewer_members() to include member contact & celebration fields
DROP FUNCTION IF EXISTS public.get_viewer_members();

CREATE FUNCTION public.get_viewer_members()
RETURNS TABLE (
    id UUID,
    name TEXT,
    mobile TEXT,
    email TEXT,
    photo TEXT,
    date_of_birth DATE,
    wedding_anniversary DATE,
    role TEXT,
    join_date DATE,
    is_active BOOLEAN
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
    IF auth.uid() IS NULL THEN
        RAISE EXCEPTION 'Authentication required';
    END IF;

    RETURN QUERY
    SELECT
        m.id,
        m.name,
        m.mobile,
        m.email,
        m.photo,
        m.date_of_birth,
        m.wedding_anniversary,
        m.role,
        m.join_date,
        m.is_active
    FROM public.member m
    WHERE m.is_active = TRUE
      AND m.deleted_at IS NULL
    ORDER BY m.name ASC;
END;
$$;

-- 3. Allow all authenticated users to query 7-day IST birthday & anniversary reminders
CREATE OR REPLACE FUNCTION public.get_upcoming_birthdays(within_days INTEGER DEFAULT 7)
RETURNS SETOF public.member
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    today_ist DATE := (NOW() AT TIME ZONE 'Asia/Kolkata')::date;
BEGIN
    IF auth.uid() IS NULL THEN
        RAISE EXCEPTION 'Authentication required';
    END IF;

    RETURN QUERY
    WITH member_next_birthday AS (
        SELECT
            m.*,
            CASE
                WHEN (m.date_of_birth + make_interval(years => (EXTRACT(YEAR FROM today_ist) - EXTRACT(YEAR FROM m.date_of_birth))::int))::date >= today_ist
                THEN (m.date_of_birth + make_interval(years => (EXTRACT(YEAR FROM today_ist) - EXTRACT(YEAR FROM m.date_of_birth))::int))::date
                ELSE (m.date_of_birth + make_interval(years => (EXTRACT(YEAR FROM today_ist) - EXTRACT(YEAR FROM m.date_of_birth) + 1)::int))::date
            END AS next_birthday
        FROM public.member m
        WHERE m.is_active = TRUE
          AND m.deleted_at IS NULL
          AND m.date_of_birth IS NOT NULL
    )
    SELECT
        id, name, mobile, email, photo, date_of_birth, wedding_anniversary,
        role, join_date, notes, is_active, created_at, updated_at, created_by, deleted_at
    FROM member_next_birthday
    WHERE next_birthday BETWEEN today_ist AND (today_ist + within_days)
    ORDER BY next_birthday ASC, name ASC;
END;
$$;

CREATE OR REPLACE FUNCTION public.get_upcoming_anniversaries(within_days INTEGER DEFAULT 7)
RETURNS SETOF public.member
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    today_ist DATE := (NOW() AT TIME ZONE 'Asia/Kolkata')::date;
BEGIN
    IF auth.uid() IS NULL THEN
        RAISE EXCEPTION 'Authentication required';
    END IF;

    RETURN QUERY
    WITH member_next_anniversary AS (
        SELECT
            m.*,
            CASE
                WHEN (m.wedding_anniversary + make_interval(years => (EXTRACT(YEAR FROM today_ist) - EXTRACT(YEAR FROM m.wedding_anniversary))::int))::date >= today_ist
                THEN (m.wedding_anniversary + make_interval(years => (EXTRACT(YEAR FROM today_ist) - EXTRACT(YEAR FROM m.wedding_anniversary))::int))::date
                ELSE (m.wedding_anniversary + make_interval(years => (EXTRACT(YEAR FROM today_ist) - EXTRACT(YEAR FROM m.wedding_anniversary) + 1)::int))::date
            END AS next_anniversary
        FROM public.member m
        WHERE m.is_active = TRUE
          AND m.deleted_at IS NULL
          AND m.wedding_anniversary IS NOT NULL
    )
    SELECT
        id, name, mobile, email, photo, date_of_birth, wedding_anniversary,
        role, join_date, notes, is_active, created_at, updated_at, created_by, deleted_at
    FROM member_next_anniversary
    WHERE next_anniversary BETWEEN today_ist AND (today_ist + within_days)
    ORDER BY next_anniversary ASC, name ASC;
END;
$$;

-- 4. Include celebration counts in get_dashboard_stats() for all authenticated users
CREATE OR REPLACE FUNCTION public.get_dashboard_stats()
RETURNS JSON
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
    today_ist DATE := (NOW() AT TIME ZONE 'Asia/Kolkata')::date;
    month_start DATE := date_trunc('month', (NOW() AT TIME ZONE 'Asia/Kolkata'))::date;
    next_month_start DATE := (date_trunc('month', (NOW() AT TIME ZONE 'Asia/Kolkata')) + INTERVAL '1 month')::date;
    caller_is_admin BOOLEAN := public.is_admin();
BEGIN
    IF auth.uid() IS NULL THEN
        RAISE EXCEPTION 'Authentication required';
    END IF;

    RETURN json_build_object(
        'active_member_count', (
            SELECT COUNT(*) FROM public.member
            WHERE is_active = TRUE AND deleted_at IS NULL
        ),
        'upcoming_event_count', (
            SELECT COUNT(*) FROM public.event
            WHERE event_date >= today_ist AND deleted_at IS NULL
        ),
        'donor_count', CASE
            WHEN caller_is_admin THEN (
                SELECT COUNT(*) FROM public.donor WHERE deleted_at IS NULL
            )
            ELSE NULL
        END,
        'this_month_donation_total', CASE
            WHEN caller_is_admin THEN (
                SELECT COALESCE(SUM(amount), 0)
                FROM public.donation
                WHERE type = 'cash'
                  AND deleted_at IS NULL
                  AND donation_date >= month_start
                  AND donation_date < next_month_start
            )
            ELSE NULL
        END,
        'upcoming_birthday_count', (
            SELECT COUNT(*) FROM public.get_upcoming_birthdays(7)
        ),
        'upcoming_anniversary_count', (
            SELECT COUNT(*) FROM public.get_upcoming_anniversaries(7)
        )
    );
END;
$$;
