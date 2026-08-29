-- ============================================================
-- Supabase Storage Buckets & Policies
-- Run this in the Supabase SQL Editor after the schema migration.
-- ============================================================

-- Create storage buckets (public: true allows image & video loading via getPublicUrl)
INSERT INTO storage.buckets (id, name, public)
VALUES ('event-photos', 'event-photos', true)
ON CONFLICT (id) DO UPDATE SET public = true;

INSERT INTO storage.buckets (id, name, public)
VALUES ('event-videos', 'event-videos', true)
ON CONFLICT (id) DO UPDATE SET public = true;

INSERT INTO storage.buckets (id, name, public)
VALUES ('member-photos', 'member-photos', true)
ON CONFLICT (id) DO UPDATE SET public = true;

INSERT INTO storage.buckets (id, name, public)
VALUES ('news-clippings', 'news-clippings', true)
ON CONFLICT (id) DO UPDATE SET public = true;

-- ============================================================
-- EVENT PHOTOS policies
-- Admin can upload/update/delete; anyone can view
-- ============================================================

DROP POLICY IF EXISTS "Admin upload event photos" ON storage.objects;
CREATE POLICY "Admin upload event photos"
    ON storage.objects FOR INSERT
    WITH CHECK (bucket_id = 'event-photos' AND (SELECT is_admin()));

DROP POLICY IF EXISTS "Admin update event photos" ON storage.objects;
CREATE POLICY "Admin update event photos"
    ON storage.objects FOR UPDATE
    USING (bucket_id = 'event-photos' AND (SELECT is_admin()));

DROP POLICY IF EXISTS "Admin delete event photos" ON storage.objects;
CREATE POLICY "Admin delete event photos"
    ON storage.objects FOR DELETE
    USING (bucket_id = 'event-photos' AND (SELECT is_admin()));

DROP POLICY IF EXISTS "Anyone view event photos" ON storage.objects;
CREATE POLICY "Anyone view event photos"
    ON storage.objects FOR SELECT
    USING (bucket_id = 'event-photos');

-- ============================================================
-- EVENT VIDEOS policies
-- ============================================================

DROP POLICY IF EXISTS "Admin upload event videos" ON storage.objects;
CREATE POLICY "Admin upload event videos"
    ON storage.objects FOR INSERT
    WITH CHECK (bucket_id = 'event-videos' AND (SELECT is_admin()));

DROP POLICY IF EXISTS "Admin update event videos" ON storage.objects;
CREATE POLICY "Admin update event videos"
    ON storage.objects FOR UPDATE
    USING (bucket_id = 'event-videos' AND (SELECT is_admin()));

DROP POLICY IF EXISTS "Admin delete event videos" ON storage.objects;
CREATE POLICY "Admin delete event videos"
    ON storage.objects FOR DELETE
    USING (bucket_id = 'event-videos' AND (SELECT is_admin()));

DROP POLICY IF EXISTS "Anyone view event videos" ON storage.objects;
CREATE POLICY "Anyone view event videos"
    ON storage.objects FOR SELECT
    USING (bucket_id = 'event-videos');

-- ============================================================
-- MEMBER PHOTOS policies
-- ============================================================

DROP POLICY IF EXISTS "Admin upload member photos" ON storage.objects;
CREATE POLICY "Admin upload member photos"
    ON storage.objects FOR INSERT
    WITH CHECK (bucket_id = 'member-photos' AND (SELECT is_admin()));

DROP POLICY IF EXISTS "Admin update member photos" ON storage.objects;
CREATE POLICY "Admin update member photos"
    ON storage.objects FOR UPDATE
    USING (bucket_id = 'member-photos' AND (SELECT is_admin()));

DROP POLICY IF EXISTS "Admin delete member photos" ON storage.objects;
CREATE POLICY "Admin delete member photos"
    ON storage.objects FOR DELETE
    USING (bucket_id = 'member-photos' AND (SELECT is_admin()));

DROP POLICY IF EXISTS "Auth users view member photos" ON storage.objects;
CREATE POLICY "Auth users view member photos"
    ON storage.objects FOR SELECT
    USING (bucket_id = 'member-photos' AND auth.uid() IS NOT NULL);

-- ============================================================
-- NEWS CLIPPINGS policies (public bucket)
-- ============================================================

DROP POLICY IF EXISTS "Admin upload news clippings" ON storage.objects;
CREATE POLICY "Admin upload news clippings"
    ON storage.objects FOR INSERT
    WITH CHECK (bucket_id = 'news-clippings' AND (SELECT is_admin()));

DROP POLICY IF EXISTS "Admin update news clippings" ON storage.objects;
CREATE POLICY "Admin update news clippings"
    ON storage.objects FOR UPDATE
    USING (bucket_id = 'news-clippings' AND (SELECT is_admin()));

DROP POLICY IF EXISTS "Admin delete news clippings" ON storage.objects;
CREATE POLICY "Admin delete news clippings"
    ON storage.objects FOR DELETE
    USING (bucket_id = 'news-clippings' AND (SELECT is_admin()));

DROP POLICY IF EXISTS "Anyone view news clippings" ON storage.objects;
CREATE POLICY "Anyone view news clippings"
    ON storage.objects FOR SELECT
    USING (bucket_id = 'news-clippings');
