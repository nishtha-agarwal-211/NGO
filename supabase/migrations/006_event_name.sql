-- ============================================================================
-- 006_event_name.sql
-- Add optional `name` column to `public.event` (e.g. "4th Annual", "3rd Annual")
-- and include it in `get_viewer_events()`.
-- ============================================================================

ALTER TABLE public.event
    ADD COLUMN IF NOT EXISTS name TEXT;

-- Drop and recreate get_viewer_events() to include event name
DROP FUNCTION IF EXISTS public.get_viewer_events();

CREATE FUNCTION public.get_viewer_events()
RETURNS TABLE (
    id UUID,
    project_id UUID,
    project_name TEXT,
    name TEXT,
    event_date DATE,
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
        e.name,
        e.event_date,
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
