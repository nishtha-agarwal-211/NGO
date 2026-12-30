-- ============================================================================
-- 002_rls_and_auth_triggers.sql
-- NGO Manager PRD v2.0 — Auth Triggers, F07 Guards, and Row-Level Security
-- ============================================================================

-- ============================================================================
-- ROLE & LINK HELPERS
-- ============================================================================

CREATE OR REPLACE FUNCTION public.is_admin()
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
    SELECT EXISTS (
        SELECT 1
        FROM public.profile
        WHERE id = auth.uid()
          AND role = 'admin'
          AND deleted_at IS NULL
    );
$$;

CREATE OR REPLACE FUNCTION public.current_member_id()
RETURNS UUID
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
    SELECT member_id
    FROM public.profile
    WHERE id = auth.uid()
      AND deleted_at IS NULL
    LIMIT 1;
$$;

-- ============================================================================
-- SIGN-UP TRIGGER: Default every new user to 'viewer'
-- ============================================================================

CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
    INSERT INTO public.profile (id, name, role, created_by)
    VALUES (
        NEW.id,
        COALESCE(NEW.raw_user_meta_data ->> 'full_name', NEW.raw_user_meta_data ->> 'name'),
        'viewer',
        NEW.id
    )
    ON CONFLICT (id) DO NOTHING;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
CREATE TRIGGER on_auth_user_created
    AFTER INSERT ON auth.users
    FOR EACH ROW EXECUTE FUNCTION public.handle_new_user();

-- ============================================================================
-- F07 GUARDS: Prevent non-admins from escalating role, linking member, or
-- editing restricted member fields
-- ============================================================================

CREATE OR REPLACE FUNCTION public.protect_profile_fields()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
    IF NOT public.is_admin() THEN
        IF NEW.role IS DISTINCT FROM OLD.role THEN
            RAISE EXCEPTION 'Only an admin can change profile role';
        END IF;
        IF NEW.member_id IS DISTINCT FROM OLD.member_id THEN
            RAISE EXCEPTION 'Only an admin can link a profile to a member';
        END IF;
        IF NEW.deleted_at IS DISTINCT FROM OLD.deleted_at THEN
            RAISE EXCEPTION 'Only an admin can delete a profile';
        END IF;
        IF NEW.created_at IS DISTINCT FROM OLD.created_at OR NEW.created_by IS DISTINCT FROM OLD.created_by THEN
            RAISE EXCEPTION 'Audit columns cannot be modified';
        END IF;
    END IF;
    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_protect_profile_fields
    BEFORE UPDATE ON public.profile
    FOR EACH ROW EXECUTE FUNCTION public.protect_profile_fields();

CREATE OR REPLACE FUNCTION public.protect_member_fields()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
    IF NOT public.is_admin() THEN
        IF NEW.role IS DISTINCT FROM OLD.role THEN
            RAISE EXCEPTION 'Only an admin can change NGO member role';
        END IF;
        IF NEW.is_active IS DISTINCT FROM OLD.is_active THEN
            RAISE EXCEPTION 'Only an admin can change member active status';
        END IF;
        IF NEW.notes IS DISTINCT FROM OLD.notes THEN
            RAISE EXCEPTION 'Only an admin can change member notes';
        END IF;
        IF NEW.join_date IS DISTINCT FROM OLD.join_date THEN
            RAISE EXCEPTION 'Only an admin can change member join date';
        END IF;
        IF NEW.deleted_at IS DISTINCT FROM OLD.deleted_at THEN
            RAISE EXCEPTION 'Only an admin can delete a member';
        END IF;
        IF NEW.created_at IS DISTINCT FROM OLD.created_at OR NEW.created_by IS DISTINCT FROM OLD.created_by THEN
            RAISE EXCEPTION 'Audit columns cannot be modified';
        END IF;
    END IF;
    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_protect_member_fields
    BEFORE UPDATE ON public.member
    FOR EACH ROW EXECUTE FUNCTION public.protect_member_fields();

-- ============================================================================
-- ENABLE ROW LEVEL SECURITY ON EVERY TABLE
-- ============================================================================

ALTER TABLE public.profile ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.member ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.donor ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.project ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.event ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.event_sheet ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.event_volunteer ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.donation ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.expense ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.media ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.news_item ENABLE ROW LEVEL SECURITY;

-- ============================================================================
-- RLS POLICIES
-- ============================================================================

-- PROFILE: Users read/update own profile; admin has full access
CREATE POLICY profile_select_own_or_admin ON public.profile
    FOR SELECT USING (
        public.is_admin()
        OR (id = auth.uid() AND deleted_at IS NULL)
    );

CREATE POLICY profile_update_own_or_admin ON public.profile
    FOR UPDATE USING (
        public.is_admin()
        OR (id = auth.uid() AND deleted_at IS NULL)
    )
    WITH CHECK (
        public.is_admin()
        OR (id = auth.uid() AND deleted_at IS NULL)
    );

CREATE POLICY profile_insert_admin ON public.profile
    FOR INSERT WITH CHECK (public.is_admin());

CREATE POLICY profile_delete_admin ON public.profile
    FOR DELETE USING (public.is_admin());

-- MEMBER: Admin full access; linked user can read/update own personal fields (F07)
-- Viewers read the directory strictly via get_viewer_members() RPC
CREATE POLICY member_select_linked_or_admin ON public.member
    FOR SELECT USING (
        public.is_admin()
        OR (id = public.current_member_id() AND deleted_at IS NULL)
    );

CREATE POLICY member_update_linked_or_admin ON public.member
    FOR UPDATE USING (
        public.is_admin()
        OR (id = public.current_member_id() AND deleted_at IS NULL)
    )
    WITH CHECK (
        public.is_admin()
        OR (id = public.current_member_id() AND deleted_at IS NULL)
    );

CREATE POLICY member_insert_admin ON public.member
    FOR INSERT WITH CHECK (public.is_admin());

CREATE POLICY member_delete_admin ON public.member
    FOR DELETE USING (public.is_admin());

-- DONOR: Admin-only
CREATE POLICY donor_admin_all ON public.donor
    FOR ALL USING (public.is_admin())
    WITH CHECK (public.is_admin());

-- PROJECT: Admin-only on base table; viewers read project name via get_viewer_events()
CREATE POLICY project_admin_all ON public.project
    FOR ALL USING (public.is_admin())
    WITH CHECK (public.is_admin());

-- EVENT: Admin-only on base table; viewers read permitted fields via get_viewer_events()
CREATE POLICY event_admin_all ON public.event
    FOR ALL USING (public.is_admin())
    WITH CHECK (public.is_admin());

-- EVENT_SHEET: Admin-only
CREATE POLICY event_sheet_admin_all ON public.event_sheet
    FOR ALL USING (public.is_admin())
    WITH CHECK (public.is_admin());

-- EVENT_VOLUNTEER: Admin-only
CREATE POLICY event_volunteer_admin_all ON public.event_volunteer
    FOR ALL USING (public.is_admin())
    WITH CHECK (public.is_admin());

-- DONATION: Admin-only
CREATE POLICY donation_admin_all ON public.donation
    FOR ALL USING (public.is_admin())
    WITH CHECK (public.is_admin());

-- EXPENSE: Admin-only
CREATE POLICY expense_admin_all ON public.expense
    FOR ALL USING (public.is_admin())
    WITH CHECK (public.is_admin());

-- MEDIA: Signed-in users read non-deleted media; admin writes
CREATE POLICY media_select_authenticated ON public.media
    FOR SELECT USING (
        auth.uid() IS NOT NULL
        AND deleted_at IS NULL
    );

CREATE POLICY media_insert_admin ON public.media
    FOR INSERT WITH CHECK (public.is_admin());

CREATE POLICY media_update_admin ON public.media
    FOR UPDATE USING (public.is_admin())
    WITH CHECK (public.is_admin());

CREATE POLICY media_delete_admin ON public.media
    FOR DELETE USING (public.is_admin());

-- NEWS_ITEM: Signed-in users read non-deleted items; admin writes
CREATE POLICY news_item_select_authenticated ON public.news_item
    FOR SELECT USING (
        auth.uid() IS NOT NULL
        AND deleted_at IS NULL
    );

CREATE POLICY news_item_insert_admin ON public.news_item
    FOR INSERT WITH CHECK (public.is_admin());

CREATE POLICY news_item_update_admin ON public.news_item
    FOR UPDATE USING (public.is_admin())
    WITH CHECK (public.is_admin());

CREATE POLICY news_item_delete_admin ON public.news_item
    FOR DELETE USING (public.is_admin());
