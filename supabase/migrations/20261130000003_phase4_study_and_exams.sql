-- ============================================================================
-- UniSphere Phase 4 Migration: Study Hub & Examination Center
-- Tables: notes, study_sessions, flashcards, quizzes, quiz_questions, quiz_attempts
-- ============================================================================

-- 1. Digital Notes table
CREATE TABLE IF NOT EXISTS public.notes (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  course_id UUID REFERENCES public.courses(id) ON DELETE SET NULL,
  subject_name TEXT NOT NULL CHECK (char_length(btrim(subject_name)) BETWEEN 1 AND 160),
  title TEXT NOT NULL CHECK (char_length(btrim(title)) BETWEEN 1 AND 200),
  content TEXT NOT NULL DEFAULT '' CHECK (char_length(content) <= 50000),
  is_pinned BOOLEAN NOT NULL DEFAULT FALSE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_notes_user_updated
  ON public.notes (user_id, is_pinned DESC, updated_at DESC);
CREATE INDEX IF NOT EXISTS idx_notes_course_id
  ON public.notes (course_id);

DROP TRIGGER IF EXISTS trg_notes_updated_at ON public.notes;
CREATE TRIGGER trg_notes_updated_at
  BEFORE UPDATE ON public.notes
  FOR EACH ROW
  EXECUTE FUNCTION public.set_updated_at();

ALTER TABLE public.notes ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS notes_owner_all ON public.notes;
CREATE POLICY notes_owner_all
  ON public.notes
  FOR ALL
  TO authenticated
  USING ((SELECT auth.uid()) = user_id)
  WITH CHECK ((SELECT auth.uid()) = user_id);

-- 2. Study Sessions (Pomodoro & manual focus tracking)
CREATE TABLE IF NOT EXISTS public.study_sessions (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  course_id UUID REFERENCES public.courses(id) ON DELETE SET NULL,
  subject_name TEXT NOT NULL CHECK (char_length(btrim(subject_name)) BETWEEN 1 AND 160),
  duration_minutes INTEGER NOT NULL CHECK (duration_minutes BETWEEN 1 AND 720),
  session_type TEXT NOT NULL DEFAULT 'pomodoro' CHECK (session_type IN ('pomodoro', 'deep_work', 'manual')),
  started_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  completed_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_study_sessions_user_completed
  ON public.study_sessions (user_id, completed_at DESC);

ALTER TABLE public.study_sessions ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS study_sessions_owner_all ON public.study_sessions;
CREATE POLICY study_sessions_owner_all
  ON public.study_sessions
  FOR ALL
  TO authenticated
  USING ((SELECT auth.uid()) = user_id)
  WITH CHECK ((SELECT auth.uid()) = user_id);

-- 3. Flashcards table (organized into custom decks via deck_name + course_id)
CREATE TABLE IF NOT EXISTS public.flashcards (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  course_id UUID REFERENCES public.courses(id) ON DELETE SET NULL,
  deck_name TEXT NOT NULL CHECK (char_length(btrim(deck_name)) BETWEEN 1 AND 140),
  front_text TEXT NOT NULL CHECK (char_length(btrim(front_text)) BETWEEN 1 AND 1000),
  back_text TEXT NOT NULL CHECK (char_length(btrim(back_text)) BETWEEN 1 AND 2000),
  mastery_level SMALLINT NOT NULL DEFAULT 0 CHECK (mastery_level BETWEEN 0 AND 2),
  last_reviewed_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_flashcards_user_deck
  ON public.flashcards (user_id, deck_name);

DROP TRIGGER IF EXISTS trg_flashcards_updated_at ON public.flashcards;
CREATE TRIGGER trg_flashcards_updated_at
  BEFORE UPDATE ON public.flashcards
  FOR EACH ROW
  EXECUTE FUNCTION public.set_updated_at();

ALTER TABLE public.flashcards ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS flashcards_owner_all ON public.flashcards;
CREATE POLICY flashcards_owner_all
  ON public.flashcards
  FOR ALL
  TO authenticated
  USING ((SELECT auth.uid()) = user_id)
  WITH CHECK ((SELECT auth.uid()) = user_id);

-- 4. Quizzes & Practice Examinations table (supports manual & Phase 7 AI generation)
CREATE TABLE IF NOT EXISTS public.quizzes (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  course_id UUID REFERENCES public.courses(id) ON DELETE SET NULL,
  course_name TEXT NOT NULL CHECK (char_length(btrim(course_name)) BETWEEN 1 AND 160),
  title TEXT NOT NULL CHECK (char_length(btrim(title)) BETWEEN 2 AND 200),
  description TEXT CHECK (description IS NULL OR char_length(description) <= 1000),
  time_limit_minutes SMALLINT CHECK (time_limit_minutes IS NULL OR (time_limit_minutes BETWEEN 1 AND 300)),
  source_type TEXT NOT NULL DEFAULT 'manual' CHECK (source_type IN ('manual', 'ai_generated')),
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_quizzes_user_created
  ON public.quizzes (user_id, created_at DESC);

DROP TRIGGER IF EXISTS trg_quizzes_updated_at ON public.quizzes;
CREATE TRIGGER trg_quizzes_updated_at
  BEFORE UPDATE ON public.quizzes
  FOR EACH ROW
  EXECUTE FUNCTION public.set_updated_at();

ALTER TABLE public.quizzes ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS quizzes_owner_all ON public.quizzes;
CREATE POLICY quizzes_owner_all
  ON public.quizzes
  FOR ALL
  TO authenticated
  USING ((SELECT auth.uid()) = user_id)
  WITH CHECK ((SELECT auth.uid()) = user_id);

-- 5. Quiz Multiple-Choice Questions table
CREATE TABLE IF NOT EXISTS public.quiz_questions (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  quiz_id UUID NOT NULL REFERENCES public.quizzes(id) ON DELETE CASCADE,
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  sort_order SMALLINT NOT NULL DEFAULT 0,
  question_text TEXT NOT NULL CHECK (char_length(btrim(question_text)) BETWEEN 2 AND 1500),
  options JSONB NOT NULL CHECK (jsonb_typeof(options) = 'array' AND jsonb_array_length(options) BETWEEN 2 AND 6),
  correct_option_index SMALLINT NOT NULL CHECK (correct_option_index >= 0),
  explanation TEXT NOT NULL DEFAULT '' CHECK (char_length(explanation) <= 2000),
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_quiz_questions_quiz_order
  ON public.quiz_questions (quiz_id, sort_order ASC);

ALTER TABLE public.quiz_questions ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS quiz_questions_owner_all ON public.quiz_questions;
CREATE POLICY quiz_questions_owner_all
  ON public.quiz_questions
  FOR ALL
  TO authenticated
  USING ((SELECT auth.uid()) = user_id)
  WITH CHECK ((SELECT auth.uid()) = user_id);

-- 6. Quiz Attempts & Score History table
CREATE TABLE IF NOT EXISTS public.quiz_attempts (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  quiz_id UUID NOT NULL REFERENCES public.quizzes(id) ON DELETE CASCADE,
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  quiz_title TEXT NOT NULL,
  course_name TEXT NOT NULL,
  total_questions SMALLINT NOT NULL CHECK (total_questions >= 1),
  correct_answers SMALLINT NOT NULL CHECK (correct_answers >= 0 AND correct_answers <= total_questions),
  duration_seconds INTEGER NOT NULL DEFAULT 0 CHECK (duration_seconds >= 0),
  timed_out BOOLEAN NOT NULL DEFAULT FALSE,
  selected_answers JSONB NOT NULL DEFAULT '{}'::jsonb,
  completed_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_quiz_attempts_user_completed
  ON public.quiz_attempts (user_id, completed_at DESC);

ALTER TABLE public.quiz_attempts ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS quiz_attempts_owner_all ON public.quiz_attempts;
CREATE POLICY quiz_attempts_owner_all
  ON public.quiz_attempts
  FOR ALL
  TO authenticated
  USING ((SELECT auth.uid()) = user_id)
  WITH CHECK ((SELECT auth.uid()) = user_id);
