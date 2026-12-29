-- ============================================================
-- 009_profile_signup_trigger.sql
-- Automatically create a public.profiles row when a new user
-- signs up via Supabase Auth (Email/Password or OAuth), and
-- link an existing public.members row if email matches.
-- ============================================================

CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER AS $$
DECLARE
    matched_member_id UUID;
BEGIN
    IF NEW.email IS NOT NULL AND NEW.email <> '' THEN
        SELECT id INTO matched_member_id
        FROM public.members
        WHERE LOWER(email) = LOWER(NEW.email)
        LIMIT 1;
    END IF;

    INSERT INTO public.profiles (id, role, member_id)
    VALUES (NEW.id, 'member', matched_member_id)
    ON CONFLICT (id) DO NOTHING;

    RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = '';

DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
CREATE TRIGGER on_auth_user_created
    AFTER INSERT ON auth.users
    FOR EACH ROW EXECUTE FUNCTION public.handle_new_user();
