-- ============================================================================
-- 009_news_event_id.sql
-- Allow linking press/news items (`public.news_item`) to a specific event.
-- ============================================================================

ALTER TABLE public.news_item
    ADD COLUMN IF NOT EXISTS event_id UUID REFERENCES public.event(id) ON DELETE SET NULL;

CREATE INDEX IF NOT EXISTS idx_news_item_event
    ON public.news_item (event_id)
    WHERE deleted_at IS NULL;
