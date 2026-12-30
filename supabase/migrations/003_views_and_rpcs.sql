-- ============================================================================
-- 003_views_and_rpcs.sql
-- NGO Manager PRD v2.0 — Viewer-Safe Projections, Celebrations (IST), Dashboard
-- ============================================================================

-- ============================================================================
-- VIEWER-SAFE PROJECTIONS (F01, F03)
-- ============================================================================

-- F01: Viewers see only active members' id, name, photo, and NGO role
CREATE OR REPLACE FUNCTION public.get_viewer_members()
RETURNS TABLE (
    id UUID,
    name TEXT,
    photo TEXT,
    role TEXT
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
    SELECT m.id, m.name, m.photo, m.role
    FROM public.member m
    WHERE m.is_active = TRUE
      AND m.deleted_at IS NULL
    ORDER BY m.name ASC;
END;
$$;

-- F03: Viewers see only project name, event date, location, and beneficiary count
CREATE OR REPLACE FUNCTION public.get_viewer_events()
RETURNS TABLE (
    id UUID,
    project_id UUID,
    project_name TEXT,
    event_date DATE,
    location TEXT,
    beneficiary_count INTEGER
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
    SELECT e.id, p.id AS project_id, p.name AS project_name, e.event_date, e.location, e.beneficiary_count
    FROM public.event e
    JOIN public.project p ON p.id = e.project_id
    WHERE e.deleted_at IS NULL
      AND p.deleted_at IS NULL
    ORDER BY e.event_date DESC;
END;
$$;

-- ============================================================================
-- F01 CELEBRATIONS (Next 7 days in India Time / Asia/Kolkata, Admin-only)
-- ============================================================================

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
    IF NOT public.is_admin() THEN
        RAISE EXCEPTION 'Admin access required';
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
    IF NOT public.is_admin() THEN
        RAISE EXCEPTION 'Admin access required';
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

-- ============================================================================
-- F06 DASHBOARD STATS (India Time / Asia/Kolkata, role-aware)
-- ============================================================================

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
        'upcoming_birthday_count', CASE
            WHEN caller_is_admin THEN (
                SELECT COUNT(*) FROM public.get_upcoming_birthdays(7)
            )
            ELSE NULL
        END,
        'upcoming_anniversary_count', CASE
            WHEN caller_is_admin THEN (
                SELECT COUNT(*) FROM public.get_upcoming_anniversaries(7)
            )
            ELSE NULL
        END
    );
END;
$$;
