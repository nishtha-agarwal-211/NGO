-- ============================================================================
-- 010_fix_dashboard_celebration_counts.sql
-- Restore non-admin-gated celebration counts in get_dashboard_stats()
-- (accidentally reverted when 007/008 redefined get_dashboard_stats()).
-- All authenticated users can already call get_upcoming_birthdays(7) and
-- get_upcoming_anniversaries(7) per 005_viewer_member_details_and_celebrations.sql.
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
        'upcoming_birthday_count', (
            SELECT COUNT(*) FROM public.get_upcoming_birthdays(7)
        ),
        'upcoming_anniversary_count', (
            SELECT COUNT(*) FROM public.get_upcoming_anniversaries(7)
        )
    );
END;
$$;
