-- ============================================================================
-- 001_initial_schema.sql
-- NGO Manager PRD v2.0 — Core PostgreSQL Schema (Single-NGO, Online-only v1.0)
-- ============================================================================

CREATE EXTENSION IF NOT EXISTS "pgcrypto";

-- ============================================================================
-- ENUMS
-- ============================================================================

CREATE TYPE public.app_role AS ENUM ('admin', 'viewer');
CREATE TYPE public.donor_type AS ENUM ('one_time', 'recurring');
CREATE TYPE public.donation_type AS ENUM ('cash', 'kind', 'service');
CREATE TYPE public.project_type AS ENUM ('recurring', 'ongoing');
CREATE TYPE public.project_status AS ENUM ('active', 'completed', 'paused');
CREATE TYPE public.media_type AS ENUM ('photo', 'video');
CREATE TYPE public.news_type AS ENUM ('article', 'clipping', 'video');

-- ============================================================================
-- SHARED TRIGGER FUNCTION FOR updated_at
-- ============================================================================

CREATE OR REPLACE FUNCTION public.set_updated_at()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = ''
AS $$
BEGIN
    NEW.updated_at := NOW();
    RETURN NEW;
END;
$$;

-- ============================================================================
-- 1. MEMBER
-- ============================================================================

CREATE TABLE public.member (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name TEXT NOT NULL,
    mobile TEXT NOT NULL,
    email TEXT,
    photo TEXT,
    date_of_birth DATE,
    wedding_anniversary DATE,
    role TEXT NOT NULL DEFAULT 'Member',
    join_date DATE NOT NULL DEFAULT (NOW() AT TIME ZONE 'Asia/Kolkata')::date,
    notes TEXT,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    created_by UUID REFERENCES auth.users(id) ON DELETE SET NULL,
    deleted_at TIMESTAMPTZ
);

CREATE INDEX idx_member_active ON public.member (is_active) WHERE deleted_at IS NULL;
CREATE INDEX idx_member_name ON public.member (name) WHERE deleted_at IS NULL;
CREATE INDEX idx_member_dob ON public.member (date_of_birth) WHERE deleted_at IS NULL;
CREATE INDEX idx_member_anniversary ON public.member (wedding_anniversary) WHERE deleted_at IS NULL;

CREATE TRIGGER trg_member_updated_at
    BEFORE UPDATE ON public.member
    FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

-- ============================================================================
-- 2. PROFILE (extends auth.users)
-- ============================================================================

CREATE TABLE public.profile (
    id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
    name TEXT,
    photo TEXT,
    mobile TEXT,
    role public.app_role NOT NULL DEFAULT 'viewer',
    member_id UUID REFERENCES public.member(id) ON DELETE SET NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    created_by UUID REFERENCES auth.users(id) ON DELETE SET NULL,
    deleted_at TIMESTAMPTZ
);

CREATE UNIQUE INDEX idx_profile_member_id ON public.profile (member_id)
    WHERE member_id IS NOT NULL AND deleted_at IS NULL;

CREATE TRIGGER trg_profile_updated_at
    BEFORE UPDATE ON public.profile
    FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

-- ============================================================================
-- 3. DONOR
-- ============================================================================

CREATE TABLE public.donor (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name TEXT NOT NULL,
    mobile TEXT NOT NULL,
    email TEXT,
    address TEXT,
    donor_type public.donor_type NOT NULL DEFAULT 'one_time',
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    created_by UUID REFERENCES auth.users(id) ON DELETE SET NULL,
    deleted_at TIMESTAMPTZ
);

CREATE UNIQUE INDEX idx_donor_mobile_active ON public.donor (mobile) WHERE deleted_at IS NULL;
CREATE INDEX idx_donor_name ON public.donor (name) WHERE deleted_at IS NULL;

CREATE TRIGGER trg_donor_updated_at
    BEFORE UPDATE ON public.donor
    FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

-- ============================================================================
-- 4. PROJECT
-- ============================================================================

CREATE TABLE public.project (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    name TEXT NOT NULL,
    type public.project_type NOT NULL DEFAULT 'ongoing',
    status public.project_status NOT NULL DEFAULT 'active',
    recurrence_rule TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    created_by UUID REFERENCES auth.users(id) ON DELETE SET NULL,
    deleted_at TIMESTAMPTZ
);

CREATE INDEX idx_project_status ON public.project (status) WHERE deleted_at IS NULL;

CREATE TRIGGER trg_project_updated_at
    BEFORE UPDATE ON public.project
    FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

-- ============================================================================
-- 5. EVENT
-- ============================================================================

CREATE TABLE public.event (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    project_id UUID NOT NULL REFERENCES public.project(id) ON DELETE RESTRICT,
    event_date DATE NOT NULL,
    location TEXT,
    beneficiary_count INTEGER NOT NULL DEFAULT 0 CHECK (beneficiary_count >= 0),
    notes TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    created_by UUID REFERENCES auth.users(id) ON DELETE SET NULL,
    deleted_at TIMESTAMPTZ
);

CREATE INDEX idx_event_project ON public.event (project_id) WHERE deleted_at IS NULL;
CREATE INDEX idx_event_date ON public.event (event_date) WHERE deleted_at IS NULL;

CREATE TRIGGER trg_event_updated_at
    BEFORE UPDATE ON public.event
    FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

-- ============================================================================
-- 6. EVENT_SHEET (admin-only Google Sheet link per event)
-- ============================================================================

CREATE TABLE public.event_sheet (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    event_id UUID NOT NULL REFERENCES public.event(id) ON DELETE CASCADE,
    sheet_url TEXT NOT NULL,
    title TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    created_by UUID REFERENCES auth.users(id) ON DELETE SET NULL,
    deleted_at TIMESTAMPTZ
);

CREATE INDEX idx_event_sheet_event ON public.event_sheet (event_id) WHERE deleted_at IS NULL;

CREATE TRIGGER trg_event_sheet_updated_at
    BEFORE UPDATE ON public.event_sheet
    FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

-- ============================================================================
-- 7. EVENT_VOLUNTEER
-- ============================================================================

CREATE TABLE public.event_volunteer (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    event_id UUID NOT NULL REFERENCES public.event(id) ON DELETE CASCADE,
    member_id UUID NOT NULL REFERENCES public.member(id) ON DELETE CASCADE,
    hours NUMERIC(6, 2) NOT NULL DEFAULT 0 CHECK (hours >= 0),
    role TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    created_by UUID REFERENCES auth.users(id) ON DELETE SET NULL,
    deleted_at TIMESTAMPTZ
);

CREATE UNIQUE INDEX idx_event_volunteer_unique ON public.event_volunteer (event_id, member_id)
    WHERE deleted_at IS NULL;

CREATE TRIGGER trg_event_volunteer_updated_at
    BEFORE UPDATE ON public.event_volunteer
    FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

-- ============================================================================
-- 8. DONATION
-- ============================================================================

CREATE TABLE public.donation (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    donor_id UUID NOT NULL REFERENCES public.donor(id) ON DELETE RESTRICT,
    donation_date DATE NOT NULL DEFAULT (NOW() AT TIME ZONE 'Asia/Kolkata')::date,
    type public.donation_type NOT NULL DEFAULT 'cash',
    amount NUMERIC(12, 2) CHECK (amount IS NULL OR amount >= 0),
    description TEXT,
    project_id UUID REFERENCES public.project(id) ON DELETE SET NULL,
    event_id UUID REFERENCES public.event(id) ON DELETE SET NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    created_by UUID REFERENCES auth.users(id) ON DELETE SET NULL,
    deleted_at TIMESTAMPTZ,
    CONSTRAINT chk_donation_amount_or_desc CHECK (
        (type = 'cash' AND amount IS NOT NULL AND amount > 0)
        OR (type IN ('kind', 'service') AND description IS NOT NULL AND length(trim(description)) > 0)
    )
);

CREATE INDEX idx_donation_donor ON public.donation (donor_id) WHERE deleted_at IS NULL;
CREATE INDEX idx_donation_date ON public.donation (donation_date) WHERE deleted_at IS NULL;
CREATE INDEX idx_donation_event ON public.donation (event_id) WHERE deleted_at IS NULL;

CREATE TRIGGER trg_donation_updated_at
    BEFORE UPDATE ON public.donation
    FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

-- ============================================================================
-- 9. EXPENSE
-- ============================================================================

CREATE TABLE public.expense (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    event_id UUID NOT NULL REFERENCES public.event(id) ON DELETE CASCADE,
    amount NUMERIC(12, 2) NOT NULL CHECK (amount >= 0),
    description TEXT NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    created_by UUID REFERENCES auth.users(id) ON DELETE SET NULL,
    deleted_at TIMESTAMPTZ
);

CREATE INDEX idx_expense_event ON public.expense (event_id) WHERE deleted_at IS NULL;

CREATE TRIGGER trg_expense_updated_at
    BEFORE UPDATE ON public.expense
    FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

-- ============================================================================
-- 10. MEDIA (R2 photos + Google Drive video links)
-- ============================================================================

CREATE TABLE public.media (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    event_id UUID NOT NULL REFERENCES public.event(id) ON DELETE CASCADE,
    media_type public.media_type NOT NULL,
    file_path TEXT,
    external_url TEXT,
    title TEXT,
    thumbnail_path TEXT,
    size_bytes BIGINT CHECK (size_bytes IS NULL OR size_bytes >= 0),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    created_by UUID REFERENCES auth.users(id) ON DELETE SET NULL,
    deleted_at TIMESTAMPTZ,
    CONSTRAINT chk_media_location CHECK (
        (media_type = 'photo' AND file_path IS NOT NULL)
        OR (media_type = 'video' AND external_url IS NOT NULL)
    )
);

CREATE INDEX idx_media_event ON public.media (event_id) WHERE deleted_at IS NULL;

CREATE TRIGGER trg_media_updated_at
    BEFORE UPDATE ON public.media
    FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

-- ============================================================================
-- 11. NEWS_ITEM (Press Archive — sign-in required)
-- ============================================================================

CREATE TABLE public.news_item (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    title TEXT NOT NULL,
    source TEXT NOT NULL,
    published_date DATE NOT NULL,
    type public.news_type NOT NULL,
    link TEXT,
    file_path TEXT,
    project_id UUID REFERENCES public.project(id) ON DELETE SET NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    created_by UUID REFERENCES auth.users(id) ON DELETE SET NULL,
    deleted_at TIMESTAMPTZ,
    CONSTRAINT chk_news_item_source CHECK (link IS NOT NULL OR file_path IS NOT NULL)
);

CREATE INDEX idx_news_item_published_date ON public.news_item (published_date DESC) WHERE deleted_at IS NULL;
CREATE INDEX idx_news_item_type ON public.news_item (type) WHERE deleted_at IS NULL;

CREATE TRIGGER trg_news_item_updated_at
    BEFORE UPDATE ON public.news_item
    FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();
