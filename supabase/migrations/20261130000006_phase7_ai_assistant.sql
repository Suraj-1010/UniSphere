-- ============================================================================
-- UniSphere Phase 7 Migration: AI Student Assistant Usage Quotas & Audit Log
-- ============================================================================

CREATE TABLE IF NOT EXISTS public.ai_usage_logs (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  request_mode TEXT NOT NULL CHECK (request_mode IN ('chat', 'study_plan', 'quiz', 'summary')),
  model_name TEXT NOT NULL DEFAULT 'gemini-4-hydrogen',
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_ai_usage_user_created
  ON public.ai_usage_logs (user_id, created_at DESC);

ALTER TABLE public.ai_usage_logs ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS ai_usage_select_own ON public.ai_usage_logs;
CREATE POLICY ai_usage_select_own
  ON public.ai_usage_logs
  FOR SELECT
  TO authenticated
  USING ((SELECT auth.uid()) = user_id);

DROP POLICY IF EXISTS ai_usage_insert_own ON public.ai_usage_logs;
CREATE POLICY ai_usage_insert_own
  ON public.ai_usage_logs
  FOR INSERT
  TO authenticated
  WITH CHECK ((SELECT auth.uid()) = user_id);
