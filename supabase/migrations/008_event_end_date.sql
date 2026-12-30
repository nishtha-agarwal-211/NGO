-- ============================================================================
-- 008_event_end_date.sql
-- Support multi-day events via optional `end_date` on `public.event`.
-- NULL `end_date` represents a one-day event (on `event_date`).
-- ============================================================================

ALTER TABLE public.event
    ADD COLUMN IF NOT EXISTS end_date DATE;

ALTER TABLE public.event
    DROP CONSTRAINT IF EXISTS chk_event_end_date_after_start;

ALTER TABLE public.event
    ADD CONSTRAINT chk_event_end_date_after_start
    CHECK (end_date IS NULL OR end_date >= event_date);

DROP FUNCTION IF EXISTS public.get_viewer_events();

CREATE FUNCTION public.get_viewer_events()
RETURNS TABLE (
    id UUID,
    project_id UUID,
    project_name TEXT,
    project_status TEXT,
    name TEXT,
    event_date DATE,
    end_date DATE,
    location TEXT,
    beneficiary_count INTEGER,
    public_donor_names TEXT[]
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
        e.id,
        p.id AS project_id,
        p.name AS project_name,
        p.status::text AS project_status,
        e.name,
        e.event_date,
        e.end_date,
        e.location,
        e.beneficiary_count,
        COALESCE(
            ARRAY(
                SELECT DISTINCT dr.name
                FROM public.donation dn
                JOIN public.donor dr ON dr.id = dn.donor_id
                WHERE dn.event_id = e.id
                  AND dn.deleted_at IS NULL
                  AND dr.deleted_at IS NULL
                  AND dn.show_donor_publicly = TRUE
                ORDER BY dr.name ASC
            ),
            ARRAY[]::TEXT[]
        ) AS public_donor_names
    FROM public.event e
    JOIN public.project p ON p.id = e.project_id
    WHERE e.deleted_at IS NULL
      AND p.deleted_at IS NULL
    ORDER BY e.event_date DESC;
END;
$$;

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
            SELECT COUNT(*) FROM public.event e
            JOIN public.project p ON p.id = e.project_id
            WHERE COALESCE(e.end_date, e.event_date) >= today_ist
              AND e.deleted_at IS NULL
              AND p.deleted_at IS NULL
              AND p.status <> 'completed'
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
