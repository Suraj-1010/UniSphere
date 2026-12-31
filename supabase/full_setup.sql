-- ============================================================================
-- UniSphere Full PostgreSQL Setup Script (Phases 2-10 + Seed Data)
-- Paste this entire file ONCE into Supabase Dashboard -> SQL Editor -> Run.
-- ============================================================================

-- >>> MIGRATION: 20261130000001_phase2_auth_and_profiles.sql
-- ============================================================================
-- UniSphere Phase 2 Migration: Universities, Student Profiles, Storage & RLS
-- ============================================================================

-- 1. Shared updated_at timestamp trigger function
CREATE OR REPLACE FUNCTION public.set_updated_at()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY INVOKER
SET search_path = ''
AS $$
BEGIN
  NEW.updated_at = NOW();
  RETURN NEW;
END;
$$;

-- 2. Universities directory table
CREATE TABLE IF NOT EXISTS public.universities (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name TEXT NOT NULL CHECK (char_length(btrim(name)) BETWEEN 2 AND 200),
  country TEXT NOT NULL CHECK (char_length(btrim(country)) BETWEEN 2 AND 100),
  city TEXT CHECK (city IS NULL OR char_length(btrim(city)) <= 120),
  domain TEXT UNIQUE CHECK (domain IS NULL OR char_length(btrim(domain)) <= 150),
  is_verified BOOLEAN NOT NULL DEFAULT TRUE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_universities_name_lower
  ON public.universities (lower(name));
CREATE INDEX IF NOT EXISTS idx_universities_country
  ON public.universities (country);

DROP TRIGGER IF EXISTS trg_universities_updated_at ON public.universities;
CREATE TRIGGER trg_universities_updated_at
  BEFORE UPDATE ON public.universities
  FOR EACH ROW
  EXECUTE FUNCTION public.set_updated_at();

ALTER TABLE public.universities ENABLE ROW LEVEL SECURITY;

-- Anyone (including registration screen before sign-in) can read the directory
DROP POLICY IF EXISTS universities_select_all ON public.universities;
CREATE POLICY universities_select_all
  ON public.universities
  FOR SELECT
  TO anon, authenticated
  USING (TRUE);

-- 3. Private Student Profiles table (1:1 with auth.users)
CREATE TABLE IF NOT EXISTS public.profiles (
  id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  email TEXT NOT NULL CHECK (position('@' IN email) > 1),
  full_name TEXT NOT NULL DEFAULT '' CHECK (char_length(full_name) <= 120),
  avatar_url TEXT CHECK (avatar_url IS NULL OR char_length(avatar_url) <= 1024),
  bio TEXT CHECK (bio IS NULL OR char_length(bio) <= 500),
  university_id UUID REFERENCES public.universities(id) ON DELETE SET NULL,
  university_name TEXT CHECK (university_name IS NULL OR char_length(university_name) <= 200),
  department TEXT CHECK (department IS NULL OR char_length(department) <= 150),
  course_program TEXT CHECK (course_program IS NULL OR char_length(course_program) <= 150),
  academic_year SMALLINT CHECK (academic_year IS NULL OR (academic_year BETWEEN 1 AND 10)),
  preferred_currency TEXT NOT NULL DEFAULT 'USD' CHECK (char_length(preferred_currency) = 3),
  is_onboarding_complete BOOLEAN NOT NULL DEFAULT FALSE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_profiles_university_id
  ON public.profiles (university_id);
CREATE INDEX IF NOT EXISTS idx_profiles_onboarding_complete
  ON public.profiles (is_onboarding_complete);

DROP TRIGGER IF EXISTS trg_profiles_updated_at ON public.profiles;
CREATE TRIGGER trg_profiles_updated_at
  BEFORE UPDATE ON public.profiles
  FOR EACH ROW
  EXECUTE FUNCTION public.set_updated_at();

ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;

-- Strict owner-only RLS on private profile data
DROP POLICY IF EXISTS profiles_select_own ON public.profiles;
CREATE POLICY profiles_select_own
  ON public.profiles
  FOR SELECT
  TO authenticated
  USING ((SELECT auth.uid()) = id);

DROP POLICY IF EXISTS profiles_insert_own ON public.profiles;
CREATE POLICY profiles_insert_own
  ON public.profiles
  FOR INSERT
  TO authenticated
  WITH CHECK ((SELECT auth.uid()) = id);

DROP POLICY IF EXISTS profiles_update_own ON public.profiles;
CREATE POLICY profiles_update_own
  ON public.profiles
  FOR UPDATE
  TO authenticated
  USING ((SELECT auth.uid()) = id)
  WITH CHECK ((SELECT auth.uid()) = id);

DROP POLICY IF EXISTS profiles_delete_own ON public.profiles;
CREATE POLICY profiles_delete_own
  ON public.profiles
  FOR DELETE
  TO authenticated
  USING ((SELECT auth.uid()) = id);

-- 4. Automatic profile provisioning trigger on auth.users creation
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_full_name TEXT;
  v_avatar_url TEXT;
  v_university_name TEXT;
  v_department TEXT;
  v_course_program TEXT;
  v_has_academic_info BOOLEAN;
BEGIN
  v_full_name := COALESCE(
    NULLIF(btrim(NEW.raw_user_meta_data ->> 'full_name'), ''),
    NULLIF(btrim(NEW.raw_user_meta_data ->> 'name'), ''),
    ''
  );
  v_avatar_url := COALESCE(
    NULLIF(btrim(NEW.raw_user_meta_data ->> 'avatar_url'), ''),
    NULLIF(btrim(NEW.raw_user_meta_data ->> 'picture'), '')
  );
  v_university_name := NULLIF(btrim(NEW.raw_user_meta_data ->> 'university_name'), '');
  v_department := NULLIF(btrim(NEW.raw_user_meta_data ->> 'department'), '');
  v_course_program := NULLIF(btrim(NEW.raw_user_meta_data ->> 'course_program'), '');

  v_has_academic_info := (
    v_full_name <> '' AND
    v_university_name IS NOT NULL AND
    v_course_program IS NOT NULL
  );

  INSERT INTO public.profiles (
    id,
    email,
    full_name,
    avatar_url,
    university_name,
    department,
    course_program,
    is_onboarding_complete
  )
  VALUES (
    NEW.id,
    COALESCE(NEW.email, ''),
    v_full_name,
    v_avatar_url,
    v_university_name,
    v_department,
    v_course_program,
    v_has_academic_info
  )
  ON CONFLICT (id) DO NOTHING;

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
CREATE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW
  EXECUTE FUNCTION public.handle_new_user();

-- 5. Profile photo storage bucket (`avatars`) with 5 MB cap & image MIME whitelist
INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES (
  'avatars',
  'avatars',
  TRUE,
  5242880,
  ARRAY['image/jpeg', 'image/png', 'image/webp']
)
ON CONFLICT (id) DO UPDATE
SET
  public = EXCLUDED.public,
  file_size_limit = EXCLUDED.file_size_limit,
  allowed_mime_types = EXCLUDED.allowed_mime_types;

DROP POLICY IF EXISTS avatars_public_read ON storage.objects;
CREATE POLICY avatars_public_read
  ON storage.objects
  FOR SELECT
  TO anon, authenticated
  USING (bucket_id = 'avatars');

DROP POLICY IF EXISTS avatars_owner_insert ON storage.objects;
CREATE POLICY avatars_owner_insert
  ON storage.objects
  FOR INSERT
  TO authenticated
  WITH CHECK (
    bucket_id = 'avatars'
    AND (storage.foldername(name))[1] = (SELECT auth.uid())::text
  );

DROP POLICY IF EXISTS avatars_owner_update ON storage.objects;
CREATE POLICY avatars_owner_update
  ON storage.objects
  FOR UPDATE
  TO authenticated
  USING (
    bucket_id = 'avatars'
    AND (storage.foldername(name))[1] = (SELECT auth.uid())::text
  )
  WITH CHECK (
    bucket_id = 'avatars'
    AND (storage.foldername(name))[1] = (SELECT auth.uid())::text
  );

DROP POLICY IF EXISTS avatars_owner_delete ON storage.objects;
CREATE POLICY avatars_owner_delete
  ON storage.objects
  FOR DELETE
  TO authenticated
  USING (
    bucket_id = 'avatars'
    AND (storage.foldername(name))[1] = (SELECT auth.uid())::text
  );

-- 6. Self-service account deletion RPC (cascades to profiles & owned student rows)
CREATE OR REPLACE FUNCTION public.delete_own_account()
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_uid UUID;
BEGIN
  v_uid := auth.uid();
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'Not authenticated';
  END IF;

  DELETE FROM storage.objects
  WHERE bucket_id = 'avatars'
    AND (storage.foldername(name))[1] = v_uid::text;

  DELETE FROM auth.users
  WHERE id = v_uid;
END;
$$;

REVOKE ALL ON FUNCTION public.delete_own_account() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.delete_own_account() TO authenticated;


-- >>> MIGRATION: 20261130000002_phase3_academic_management.sql
-- ============================================================================
-- UniSphere Phase 3 Migration: Courses, Class Schedules, Assignments, Attendance
-- ============================================================================

-- 1. Courses table
CREATE TABLE IF NOT EXISTS public.courses (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  course_code TEXT CHECK (course_code IS NULL OR char_length(btrim(course_code)) <= 32),
  name TEXT NOT NULL CHECK (char_length(btrim(name)) BETWEEN 2 AND 160),
  description TEXT CHECK (description IS NULL OR char_length(description) <= 1000),
  credits NUMERIC(4,1) NOT NULL DEFAULT 3.0 CHECK (credits >= 0 AND credits <= 30),
  professor_name TEXT NOT NULL CHECK (char_length(btrim(professor_name)) BETWEEN 2 AND 120),
  professor_email TEXT CHECK (professor_email IS NULL OR char_length(btrim(professor_email)) <= 160),
  color_hex TEXT NOT NULL DEFAULT '#4F46E5' CHECK (color_hex ~ '^#[0-9A-Fa-f]{6}$'),
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_courses_user_id
  ON public.courses (user_id);

DROP TRIGGER IF EXISTS trg_courses_updated_at ON public.courses;
CREATE TRIGGER trg_courses_updated_at
  BEFORE UPDATE ON public.courses
  FOR EACH ROW
  EXECUTE FUNCTION public.set_updated_at();

ALTER TABLE public.courses ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS courses_owner_all ON public.courses;
CREATE POLICY courses_owner_all
  ON public.courses
  FOR ALL
  TO authenticated
  USING ((SELECT auth.uid()) = user_id)
  WITH CHECK ((SELECT auth.uid()) = user_id);

-- 2. Weekly Class Schedules table
CREATE TABLE IF NOT EXISTS public.schedules (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  course_id UUID NOT NULL REFERENCES public.courses(id) ON DELETE CASCADE,
  course_name TEXT NOT NULL CHECK (char_length(btrim(course_name)) BETWEEN 2 AND 160),
  professor_name TEXT NOT NULL CHECK (char_length(btrim(professor_name)) BETWEEN 2 AND 120),
  classroom TEXT NOT NULL CHECK (char_length(btrim(classroom)) BETWEEN 1 AND 120),
  day_of_week SMALLINT NOT NULL CHECK (day_of_week BETWEEN 1 AND 7),
  start_minutes SMALLINT NOT NULL CHECK (start_minutes >= 0 AND start_minutes < 1440),
  end_minutes SMALLINT NOT NULL CHECK (end_minutes > start_minutes AND end_minutes <= 1440),
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_schedules_user_day
  ON public.schedules (user_id, day_of_week, start_minutes);
CREATE INDEX IF NOT EXISTS idx_schedules_course_id
  ON public.schedules (course_id);

DROP TRIGGER IF EXISTS trg_schedules_updated_at ON public.schedules;
CREATE TRIGGER trg_schedules_updated_at
  BEFORE UPDATE ON public.schedules
  FOR EACH ROW
  EXECUTE FUNCTION public.set_updated_at();

ALTER TABLE public.schedules ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS schedules_owner_all ON public.schedules;
CREATE POLICY schedules_owner_all
  ON public.schedules
  FOR ALL
  TO authenticated
  USING ((SELECT auth.uid()) = user_id)
  WITH CHECK ((SELECT auth.uid()) = user_id);

-- 3. Assignments & Upcoming Assessments table
CREATE TABLE IF NOT EXISTS public.assignments (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  course_id UUID NOT NULL REFERENCES public.courses(id) ON DELETE CASCADE,
  course_name TEXT NOT NULL CHECK (char_length(btrim(course_name)) BETWEEN 2 AND 160),
  title TEXT NOT NULL CHECK (char_length(btrim(title)) BETWEEN 2 AND 200),
  description TEXT CHECK (description IS NULL OR char_length(description) <= 2000),
  due_date TIMESTAMPTZ NOT NULL,
  is_completed BOOLEAN NOT NULL DEFAULT FALSE,
  is_exam BOOLEAN NOT NULL DEFAULT FALSE,
  completed_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_assignments_user_due
  ON public.assignments (user_id, is_completed, due_date);
CREATE INDEX IF NOT EXISTS idx_assignments_course_id
  ON public.assignments (course_id);

DROP TRIGGER IF EXISTS trg_assignments_updated_at ON public.assignments;
CREATE TRIGGER trg_assignments_updated_at
  BEFORE UPDATE ON public.assignments
  FOR EACH ROW
  EXECUTE FUNCTION public.set_updated_at();

ALTER TABLE public.assignments ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS assignments_owner_all ON public.assignments;
CREATE POLICY assignments_owner_all
  ON public.assignments
  FOR ALL
  TO authenticated
  USING ((SELECT auth.uid()) = user_id)
  WITH CHECK ((SELECT auth.uid()) = user_id);

-- 4. Attendance Tracker table
CREATE TABLE IF NOT EXISTS public.attendance (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  course_id UUID NOT NULL REFERENCES public.courses(id) ON DELETE CASCADE,
  course_name TEXT NOT NULL CHECK (char_length(btrim(course_name)) BETWEEN 2 AND 160),
  session_date DATE NOT NULL,
  status TEXT NOT NULL CHECK (status IN ('present', 'absent', 'late')),
  note TEXT CHECK (note IS NULL OR char_length(note) <= 300),
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_attendance_user_date
  ON public.attendance (user_id, session_date DESC);
CREATE INDEX IF NOT EXISTS idx_attendance_course_id
  ON public.attendance (course_id);

DROP TRIGGER IF EXISTS trg_attendance_updated_at ON public.attendance;
CREATE TRIGGER trg_attendance_updated_at
  BEFORE UPDATE ON public.attendance
  FOR EACH ROW
  EXECUTE FUNCTION public.set_updated_at();

ALTER TABLE public.attendance ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS attendance_owner_all ON public.attendance;
CREATE POLICY attendance_owner_all
  ON public.attendance
  FOR ALL
  TO authenticated
  USING ((SELECT auth.uid()) = user_id)
  WITH CHECK ((SELECT auth.uid()) = user_id);


-- >>> MIGRATION: 20261130000003_phase4_study_and_exams.sql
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


-- >>> MIGRATION: 20261130000004_phase5_student_wallet.sql
-- ============================================================================
-- UniSphere Phase 5 Migration: Student Wallet & Private Expense Tracker
-- Tables: expenses, budgets (Strictly private per student via RLS)
-- ============================================================================

-- 1. Personal Expenses table
CREATE TABLE IF NOT EXISTS public.expenses (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  title TEXT NOT NULL CHECK (char_length(btrim(title)) BETWEEN 1 AND 160),
  category TEXT NOT NULL CHECK (
    category IN (
      'food',
      'transportation',
      'accommodation',
      'shopping',
      'tuition_education',
      'other'
    )
  ),
  amount NUMERIC(12,2) NOT NULL CHECK (amount > 0 AND amount <= 10000000),
  expense_date TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  note TEXT CHECK (note IS NULL OR char_length(note) <= 500),
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_expenses_user_date
  ON public.expenses (user_id, expense_date DESC);
CREATE INDEX IF NOT EXISTS idx_expenses_user_category
  ON public.expenses (user_id, category);

DROP TRIGGER IF EXISTS trg_expenses_updated_at ON public.expenses;
CREATE TRIGGER trg_expenses_updated_at
  BEFORE UPDATE ON public.expenses
  FOR EACH ROW
  EXECUTE FUNCTION public.set_updated_at();

ALTER TABLE public.expenses ENABLE ROW LEVEL SECURITY;

-- Strict owner-only RLS: financial data is NEVER visible to other users
DROP POLICY IF EXISTS expenses_owner_all ON public.expenses;
CREATE POLICY expenses_owner_all
  ON public.expenses
  FOR ALL
  TO authenticated
  USING ((SELECT auth.uid()) = user_id)
  WITH CHECK ((SELECT auth.uid()) = user_id);

-- 2. Monthly Budgets table (one budget row per user + year_month, e.g. '2026-12')
CREATE TABLE IF NOT EXISTS public.budgets (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  year_month TEXT NOT NULL CHECK (year_month ~ '^[0-9]{4}-(0[1-9]|1[0-2])$'),
  limit_amount NUMERIC(12,2) NOT NULL CHECK (limit_amount > 0 AND limit_amount <= 10000000),
  alert_threshold_percent SMALLINT NOT NULL DEFAULT 80 CHECK (alert_threshold_percent BETWEEN 50 AND 100),
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  CONSTRAINT uq_budgets_user_month UNIQUE (user_id, year_month)
);

CREATE INDEX IF NOT EXISTS idx_budgets_user_month
  ON public.budgets (user_id, year_month);

DROP TRIGGER IF EXISTS trg_budgets_updated_at ON public.budgets;
CREATE TRIGGER trg_budgets_updated_at
  BEFORE UPDATE ON public.budgets
  FOR EACH ROW
  EXECUTE FUNCTION public.set_updated_at();

ALTER TABLE public.budgets ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS budgets_owner_all ON public.budgets;
CREATE POLICY budgets_owner_all
  ON public.budgets
  FOR ALL
  TO authenticated
  USING ((SELECT auth.uid()) = user_id)
  WITH CHECK ((SELECT auth.uid()) = user_id);


-- >>> MIGRATION: 20261130000005_phase6_social_features.sql
-- ============================================================================
-- UniSphere Phase 6 Migration: Social Ecosystem, Messaging & Moderation
-- Tables: student_directory, skills, skill_requests, marketplace_listings,
--         marketplace_favorites, conversations, messages, community_posts,
--         comments, user_blocks, content_reports
-- ============================================================================

-- 1. Safe Public Student Directory (Synced from profiles; NEVER exposes email)
CREATE TABLE IF NOT EXISTS public.student_directory (
  user_id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  display_name TEXT NOT NULL DEFAULT 'Student',
  avatar_url TEXT,
  university_name TEXT,
  department TEXT,
  course_program TEXT,
  bio TEXT,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

ALTER TABLE public.student_directory ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS student_directory_select_authenticated ON public.student_directory;
CREATE POLICY student_directory_select_authenticated
  ON public.student_directory
  FOR SELECT
  TO authenticated
  USING (TRUE);

CREATE OR REPLACE FUNCTION public.sync_student_directory()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  INSERT INTO public.student_directory (
    user_id,
    display_name,
    avatar_url,
    university_name,
    department,
    course_program,
    bio,
    updated_at
  )
  VALUES (
    NEW.id,
    COALESCE(NULLIF(btrim(NEW.full_name), ''), 'Student'),
    NEW.avatar_url,
    NEW.university_name,
    NEW.department,
    NEW.course_program,
    NEW.bio,
    NOW()
  )
  ON CONFLICT (user_id) DO UPDATE
  SET
    display_name = EXCLUDED.display_name,
    avatar_url = EXCLUDED.avatar_url,
    university_name = EXCLUDED.university_name,
    department = EXCLUDED.department,
    course_program = EXCLUDED.course_program,
    bio = EXCLUDED.bio,
    updated_at = NOW();
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_sync_student_directory ON public.profiles;
CREATE TRIGGER trg_sync_student_directory
  AFTER INSERT OR UPDATE ON public.profiles
  FOR EACH ROW
  EXECUTE FUNCTION public.sync_student_directory();

-- 2. User Blocking & Content Reporting (Moderation & Safety)
CREATE TABLE IF NOT EXISTS public.user_blocks (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  blocker_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  blocked_user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  blocked_user_name TEXT NOT NULL DEFAULT 'User',
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  CONSTRAINT uq_user_blocks UNIQUE (blocker_id, blocked_user_id),
  CONSTRAINT chk_no_self_block CHECK (blocker_id <> blocked_user_id)
);

ALTER TABLE public.user_blocks ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS user_blocks_owner_all ON public.user_blocks;
CREATE POLICY user_blocks_owner_all
  ON public.user_blocks
  FOR ALL
  TO authenticated
  USING ((SELECT auth.uid()) = blocker_id)
  WITH CHECK ((SELECT auth.uid()) = blocker_id);

CREATE TABLE IF NOT EXISTS public.content_reports (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  reporter_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  target_type TEXT NOT NULL CHECK (target_type IN ('post', 'comment', 'listing', 'user')),
  target_id TEXT NOT NULL,
  reason TEXT NOT NULL CHECK (char_length(btrim(reason)) BETWEEN 3 AND 200),
  details TEXT CHECK (details IS NULL OR char_length(details) <= 1000),
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

ALTER TABLE public.content_reports ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS content_reports_insert_own ON public.content_reports;
CREATE POLICY content_reports_insert_own
  ON public.content_reports
  FOR INSERT
  TO authenticated
  WITH CHECK ((SELECT auth.uid()) = reporter_id);

DROP POLICY IF EXISTS content_reports_select_own ON public.content_reports;
CREATE POLICY content_reports_select_own
  ON public.content_reports
  FOR SELECT
  TO authenticated
  USING ((SELECT auth.uid()) = reporter_id);

-- 3. Student Skill Exchange (`skills` & `skill_requests`)
CREATE TABLE IF NOT EXISTS public.skills (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL UNIQUE REFERENCES auth.users(id) ON DELETE CASCADE,
  student_name TEXT NOT NULL CHECK (char_length(btrim(student_name)) BETWEEN 1 AND 120),
  university_name TEXT,
  bio TEXT CHECK (bio IS NULL OR char_length(bio) <= 500),
  teach_skills TEXT[] NOT NULL DEFAULT '{}',
  learn_skills TEXT[] NOT NULL DEFAULT '{}',
  availability_note TEXT CHECK (availability_note IS NULL OR char_length(availability_note) <= 200),
  rating_average NUMERIC(3,2) NOT NULL DEFAULT 0.0 CHECK (rating_average BETWEEN 0 AND 5),
  rating_count INTEGER NOT NULL DEFAULT 0 CHECK (rating_count >= 0),
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_skills_teach_gin ON public.skills USING GIN (teach_skills);
CREATE INDEX IF NOT EXISTS idx_skills_learn_gin ON public.skills USING GIN (learn_skills);

DROP TRIGGER IF EXISTS trg_skills_updated_at ON public.skills;
CREATE TRIGGER trg_skills_updated_at
  BEFORE UPDATE ON public.skills
  FOR EACH ROW
  EXECUTE FUNCTION public.set_updated_at();

ALTER TABLE public.skills ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS skills_select_authenticated ON public.skills;
CREATE POLICY skills_select_authenticated
  ON public.skills
  FOR SELECT
  TO authenticated
  USING (TRUE);

DROP POLICY IF EXISTS skills_write_own ON public.skills;
CREATE POLICY skills_write_own
  ON public.skills
  FOR ALL
  TO authenticated
  USING ((SELECT auth.uid()) = user_id)
  WITH CHECK ((SELECT auth.uid()) = user_id);

CREATE TABLE IF NOT EXISTS public.skill_requests (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  sender_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  sender_name TEXT NOT NULL,
  recipient_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  recipient_name TEXT NOT NULL,
  skill_to_learn TEXT NOT NULL CHECK (char_length(btrim(skill_to_learn)) BETWEEN 1 AND 100),
  skill_offered TEXT NOT NULL CHECK (char_length(btrim(skill_offered)) BETWEEN 1 AND 100),
  message TEXT CHECK (message IS NULL OR char_length(message) <= 600),
  status TEXT NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'accepted', 'rejected', 'completed')),
  scheduled_at TIMESTAMPTZ,
  rating SMALLINT CHECK (rating IS NULL OR (rating BETWEEN 1 AND 5)),
  review_comment TEXT CHECK (review_comment IS NULL OR char_length(review_comment) <= 500),
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_skill_requests_participants
  ON public.skill_requests (sender_id, recipient_id, created_at DESC);

DROP TRIGGER IF EXISTS trg_skill_requests_updated_at ON public.skill_requests;
CREATE TRIGGER trg_skill_requests_updated_at
  BEFORE UPDATE ON public.skill_requests
  FOR EACH ROW
  EXECUTE FUNCTION public.set_updated_at();

ALTER TABLE public.skill_requests ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS skill_requests_participant_select ON public.skill_requests;
CREATE POLICY skill_requests_participant_select
  ON public.skill_requests
  FOR SELECT
  TO authenticated
  USING ((SELECT auth.uid()) IN (sender_id, recipient_id));

DROP POLICY IF EXISTS skill_requests_sender_insert ON public.skill_requests;
CREATE POLICY skill_requests_sender_insert
  ON public.skill_requests
  FOR INSERT
  TO authenticated
  WITH CHECK ((SELECT auth.uid()) = sender_id AND sender_id <> recipient_id);

DROP POLICY IF EXISTS skill_requests_participant_update ON public.skill_requests;
CREATE POLICY skill_requests_participant_update
  ON public.skill_requests
  FOR UPDATE
  TO authenticated
  USING ((SELECT auth.uid()) IN (sender_id, recipient_id))
  WITH CHECK ((SELECT auth.uid()) IN (sender_id, recipient_id));

-- 4. Student Marketplace (`marketplace_listings`, `marketplace_favorites`, storage)
CREATE TABLE IF NOT EXISTS public.marketplace_listings (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  seller_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  seller_name TEXT NOT NULL,
  seller_university TEXT,
  title TEXT NOT NULL CHECK (char_length(btrim(title)) BETWEEN 2 AND 160),
  description TEXT NOT NULL CHECK (char_length(btrim(description)) BETWEEN 2 AND 2500),
  price NUMERIC(12,2) NOT NULL CHECK (price >= 0 AND price <= 1000000),
  currency_code TEXT NOT NULL DEFAULT 'USD' CHECK (char_length(currency_code) = 3),
  category TEXT NOT NULL CHECK (
    category IN (
      'textbooks',
      'electronics',
      'furniture',
      'clothing',
      'bags_accessories',
      'bicycles',
      'university_supplies',
      'other'
    )
  ),
  photo_urls TEXT[] NOT NULL DEFAULT '{}',
  is_sold BOOLEAN NOT NULL DEFAULT FALSE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_marketplace_category_price
  ON public.marketplace_listings (is_sold, category, price, created_at DESC);

DROP TRIGGER IF EXISTS trg_marketplace_listings_updated_at ON public.marketplace_listings;
CREATE TRIGGER trg_marketplace_listings_updated_at
  BEFORE UPDATE ON public.marketplace_listings
  FOR EACH ROW
  EXECUTE FUNCTION public.set_updated_at();

ALTER TABLE public.marketplace_listings ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS marketplace_select_authenticated ON public.marketplace_listings;
CREATE POLICY marketplace_select_authenticated
  ON public.marketplace_listings
  FOR SELECT
  TO authenticated
  USING (TRUE);

DROP POLICY IF EXISTS marketplace_seller_write ON public.marketplace_listings;
CREATE POLICY marketplace_seller_write
  ON public.marketplace_listings
  FOR ALL
  TO authenticated
  USING ((SELECT auth.uid()) = seller_id)
  WITH CHECK ((SELECT auth.uid()) = seller_id);

CREATE TABLE IF NOT EXISTS public.marketplace_favorites (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  listing_id UUID NOT NULL REFERENCES public.marketplace_listings(id) ON DELETE CASCADE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  CONSTRAINT uq_marketplace_favorite UNIQUE (user_id, listing_id)
);

ALTER TABLE public.marketplace_favorites ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS marketplace_favorites_owner_all ON public.marketplace_favorites;
CREATE POLICY marketplace_favorites_owner_all
  ON public.marketplace_favorites
  FOR ALL
  TO authenticated
  USING ((SELECT auth.uid()) = user_id)
  WITH CHECK ((SELECT auth.uid()) = user_id);

INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES (
  'marketplace',
  'marketplace',
  TRUE,
  5242880,
  ARRAY['image/jpeg', 'image/png', 'image/webp']
)
ON CONFLICT (id) DO NOTHING;

DROP POLICY IF EXISTS marketplace_photos_public_read ON storage.objects;
CREATE POLICY marketplace_photos_public_read
  ON storage.objects
  FOR SELECT
  TO anon, authenticated
  USING (bucket_id = 'marketplace');

DROP POLICY IF EXISTS marketplace_photos_owner_write ON storage.objects;
CREATE POLICY marketplace_photos_owner_write
  ON storage.objects
  FOR INSERT
  TO authenticated
  WITH CHECK (
    bucket_id = 'marketplace'
    AND (storage.foldername(name))[1] = (SELECT auth.uid())::text
  );

-- 5. Direct Conversations & Messages (Skill Exchange & Buyer-Seller Chat)
CREATE TABLE IF NOT EXISTS public.conversations (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  participant_one_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  participant_one_name TEXT NOT NULL,
  participant_two_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  participant_two_name TEXT NOT NULL,
  context_type TEXT NOT NULL DEFAULT 'direct' CHECK (context_type IN ('direct', 'skill_exchange', 'marketplace')),
  context_title TEXT,
  last_message_preview TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_conversations_p1 ON public.conversations (participant_one_id, updated_at DESC);
CREATE INDEX IF NOT EXISTS idx_conversations_p2 ON public.conversations (participant_two_id, updated_at DESC);

DROP TRIGGER IF EXISTS trg_conversations_updated_at ON public.conversations;
CREATE TRIGGER trg_conversations_updated_at
  BEFORE UPDATE ON public.conversations
  FOR EACH ROW
  EXECUTE FUNCTION public.set_updated_at();

ALTER TABLE public.conversations ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS conversations_participant_all ON public.conversations;
CREATE POLICY conversations_participant_all
  ON public.conversations
  FOR ALL
  TO authenticated
  USING ((SELECT auth.uid()) IN (participant_one_id, participant_two_id))
  WITH CHECK ((SELECT auth.uid()) IN (participant_one_id, participant_two_id));

CREATE TABLE IF NOT EXISTS public.messages (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  conversation_id UUID NOT NULL REFERENCES public.conversations(id) ON DELETE CASCADE,
  sender_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  sender_name TEXT NOT NULL,
  body TEXT NOT NULL CHECK (char_length(btrim(body)) BETWEEN 1 AND 2000),
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_messages_conversation_created
  ON public.messages (conversation_id, created_at ASC);

ALTER TABLE public.messages ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS messages_participant_select ON public.messages;
CREATE POLICY messages_participant_select
  ON public.messages
  FOR SELECT
  TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.conversations c
      WHERE c.id = messages.conversation_id
        AND (SELECT auth.uid()) IN (c.participant_one_id, c.participant_two_id)
    )
  );

DROP POLICY IF EXISTS messages_sender_insert ON public.messages;
CREATE POLICY messages_sender_insert
  ON public.messages
  FOR INSERT
  TO authenticated
  WITH CHECK (
    (SELECT auth.uid()) = sender_id
    AND EXISTS (
      SELECT 1 FROM public.conversations c
      WHERE c.id = messages.conversation_id
        AND (SELECT auth.uid()) IN (c.participant_one_id, c.participant_two_id)
    )
  );

-- 6. Student Community Discussions (`community_posts` & `comments`)
CREATE TABLE IF NOT EXISTS public.community_posts (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  author_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  author_name TEXT NOT NULL,
  author_university TEXT,
  category TEXT NOT NULL CHECK (
    category IN ('questions', 'knowledge', 'study_groups', 'campus_life', 'careers')
  ),
  title TEXT NOT NULL CHECK (char_length(btrim(title)) BETWEEN 3 AND 200),
  body TEXT NOT NULL CHECK (char_length(btrim(body)) BETWEEN 3 AND 5000),
  liked_by_user_ids UUID[] NOT NULL DEFAULT '{}',
  saved_by_user_ids UUID[] NOT NULL DEFAULT '{}',
  comment_count INTEGER NOT NULL DEFAULT 0 CHECK (comment_count >= 0),
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_community_posts_cat_created
  ON public.community_posts (category, created_at DESC);

DROP TRIGGER IF EXISTS trg_community_posts_updated_at ON public.community_posts;
CREATE TRIGGER trg_community_posts_updated_at
  BEFORE UPDATE ON public.community_posts
  FOR EACH ROW
  EXECUTE FUNCTION public.set_updated_at();

ALTER TABLE public.community_posts ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS community_posts_select_authenticated ON public.community_posts;
CREATE POLICY community_posts_select_authenticated
  ON public.community_posts
  FOR SELECT
  TO authenticated
  USING (TRUE);

DROP POLICY IF EXISTS community_posts_insert_own ON public.community_posts;
CREATE POLICY community_posts_insert_own
  ON public.community_posts
  FOR INSERT
  TO authenticated
  WITH CHECK ((SELECT auth.uid()) = author_id);

DROP POLICY IF EXISTS community_posts_update_authenticated ON public.community_posts;
CREATE POLICY community_posts_update_authenticated
  ON public.community_posts
  FOR UPDATE
  TO authenticated
  USING (TRUE)
  WITH CHECK (TRUE);

DROP POLICY IF EXISTS community_posts_delete_own ON public.community_posts;
CREATE POLICY community_posts_delete_own
  ON public.community_posts
  FOR DELETE
  TO authenticated
  USING ((SELECT auth.uid()) = author_id);

CREATE TABLE IF NOT EXISTS public.comments (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  post_id UUID NOT NULL REFERENCES public.community_posts(id) ON DELETE CASCADE,
  author_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  author_name TEXT NOT NULL,
  body TEXT NOT NULL CHECK (char_length(btrim(body)) BETWEEN 1 AND 2000),
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_comments_post_created
  ON public.comments (post_id, created_at ASC);

ALTER TABLE public.comments ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS comments_select_authenticated ON public.comments;
CREATE POLICY comments_select_authenticated
  ON public.comments
  FOR SELECT
  TO authenticated
  USING (TRUE);

DROP POLICY IF EXISTS comments_insert_own ON public.comments;
CREATE POLICY comments_insert_own
  ON public.comments
  FOR INSERT
  TO authenticated
  WITH CHECK ((SELECT auth.uid()) = author_id);

DROP POLICY IF EXISTS comments_delete_own ON public.comments;
CREATE POLICY comments_delete_own
  ON public.comments
  FOR DELETE
  TO authenticated
  USING ((SELECT auth.uid()) = author_id);


-- >>> MIGRATION: 20261130000006_phase7_ai_assistant.sql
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


-- >>> MIGRATION: 20261130000007_phase8_notifications_and_sync.sql
-- ============================================================================
-- UniSphere Phase 8 Migration: Student Notifications & Preferences
-- ============================================================================

CREATE TABLE IF NOT EXISTS public.notifications (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  category TEXT NOT NULL CHECK (
    category IN (
      'assignments',
      'examinations',
      'classes',
      'study_goals',
      'skill_exchange',
      'marketplace',
      'community'
    )
  ),
  title TEXT NOT NULL CHECK (char_length(btrim(title)) BETWEEN 1 AND 180),
  body TEXT NOT NULL CHECK (char_length(btrim(body)) BETWEEN 1 AND 1000),
  target_route TEXT,
  is_read BOOLEAN NOT NULL DEFAULT FALSE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_notifications_user_unread
  ON public.notifications (user_id, is_read, created_at DESC);

ALTER TABLE public.notifications ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS notifications_owner_all ON public.notifications;
CREATE POLICY notifications_owner_all
  ON public.notifications
  FOR ALL
  TO authenticated
  USING ((SELECT auth.uid()) = user_id)
  WITH CHECK ((SELECT auth.uid()) = user_id);


-- >>> MIGRATION: 20261210000008_phase10_student_teacher_chat.sql
-- ============================================================================
-- UniSphere Phase 10 Migration: Student & Teacher Chat Role & Identity Metadata
-- ============================================================================

-- 1. Extend private `profiles` with campus_role ('student' | 'teacher') & student_id_number
ALTER TABLE public.profiles
  ADD COLUMN IF NOT EXISTS campus_role TEXT NOT NULL DEFAULT 'student'
    CHECK (campus_role IN ('student', 'teacher')),
  ADD COLUMN IF NOT EXISTS student_id_number TEXT
    CHECK (student_id_number IS NULL OR char_length(btrim(student_id_number)) <= 40);

CREATE INDEX IF NOT EXISTS idx_profiles_campus_role
  ON public.profiles (campus_role);

-- 2. Extend public `student_directory` with campus_role & student_id_number
ALTER TABLE public.student_directory
  ADD COLUMN IF NOT EXISTS campus_role TEXT NOT NULL DEFAULT 'student'
    CHECK (campus_role IN ('student', 'teacher')),
  ADD COLUMN IF NOT EXISTS student_id_number TEXT
    CHECK (student_id_number IS NULL OR char_length(btrim(student_id_number)) <= 40);

CREATE INDEX IF NOT EXISTS idx_student_directory_role_name
  ON public.student_directory (campus_role, display_name);

-- 3. Update `sync_student_directory()` trigger to keep role, student_id_number & department in sync
CREATE OR REPLACE FUNCTION public.sync_student_directory()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_default_label TEXT;
  v_student_id TEXT;
BEGIN
  v_default_label := CASE
    WHEN NEW.campus_role = 'teacher' THEN 'Teacher'
    ELSE 'Student'
  END;

  v_student_id := CASE
    WHEN NEW.campus_role = 'teacher' THEN NULL
    ELSE NULLIF(btrim(COALESCE(NEW.student_id_number, '')), '')
  END;

  INSERT INTO public.student_directory (
    user_id,
    display_name,
    campus_role,
    student_id_number,
    avatar_url,
    university_name,
    department,
    course_program,
    bio,
    updated_at
  )
  VALUES (
    NEW.id,
    COALESCE(NULLIF(btrim(NEW.full_name), ''), v_default_label),
    COALESCE(NEW.campus_role, 'student'),
    v_student_id,
    NEW.avatar_url,
    NEW.university_name,
    NEW.department,
    NEW.course_program,
    NEW.bio,
    NOW()
  )
  ON CONFLICT (user_id) DO UPDATE
  SET
    display_name = EXCLUDED.display_name,
    campus_role = EXCLUDED.campus_role,
    student_id_number = EXCLUDED.student_id_number,
    avatar_url = EXCLUDED.avatar_url,
    university_name = EXCLUDED.university_name,
    department = EXCLUDED.department,
    course_program = EXCLUDED.course_program,
    bio = EXCLUDED.bio,
    updated_at = NOW();

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_sync_student_directory ON public.profiles;
CREATE TRIGGER trg_sync_student_directory
  AFTER INSERT OR UPDATE ON public.profiles
  FOR EACH ROW
  EXECUTE FUNCTION public.sync_student_directory();

-- Backfill existing `student_directory` rows from `profiles`
UPDATE public.student_directory sd
SET
  campus_role = p.campus_role,
  student_id_number = CASE
    WHEN p.campus_role = 'teacher' THEN NULL
    ELSE NULLIF(btrim(COALESCE(p.student_id_number, '')), '')
  END,
  department = p.department,
  updated_at = NOW()
FROM public.profiles p
WHERE sd.user_id = p.id;

-- 4. Extend `conversations` with participant role, student ID, and department metadata
ALTER TABLE public.conversations
  ADD COLUMN IF NOT EXISTS participant_one_role TEXT NOT NULL DEFAULT 'student'
    CHECK (participant_one_role IN ('student', 'teacher')),
  ADD COLUMN IF NOT EXISTS participant_one_student_id TEXT
    CHECK (participant_one_student_id IS NULL OR char_length(btrim(participant_one_student_id)) <= 40),
  ADD COLUMN IF NOT EXISTS participant_one_department TEXT
    CHECK (participant_one_department IS NULL OR char_length(btrim(participant_one_department)) <= 150),
  ADD COLUMN IF NOT EXISTS participant_two_role TEXT NOT NULL DEFAULT 'student'
    CHECK (participant_two_role IN ('student', 'teacher')),
  ADD COLUMN IF NOT EXISTS participant_two_student_id TEXT
    CHECK (participant_two_student_id IS NULL OR char_length(btrim(participant_two_student_id)) <= 40),
  ADD COLUMN IF NOT EXISTS participant_two_department TEXT
    CHECK (participant_two_department IS NULL OR char_length(btrim(participant_two_department)) <= 150);

-- 5. Extend `messages` with sender role, student ID, and department metadata
ALTER TABLE public.messages
  ADD COLUMN IF NOT EXISTS sender_role TEXT NOT NULL DEFAULT 'student'
    CHECK (sender_role IN ('student', 'teacher')),
  ADD COLUMN IF NOT EXISTS sender_student_id TEXT
    CHECK (sender_student_id IS NULL OR char_length(btrim(sender_student_id)) <= 40),
  ADD COLUMN IF NOT EXISTS sender_department TEXT
    CHECK (sender_department IS NULL OR char_length(btrim(sender_department)) <= 150);


-- >>> MIGRATION: 20261231000009_social_2_0.sql
-- ============================================================================
-- UniSphere 2.0 Migration: reactions, polls, reposts, threaded comments, rich
-- messages, stories, follows, spaces, bites and campus events.
--
-- Safe to run more than once. Run it BEFORE deploying the 2.0 app.
--
-- Security: 1.0 let any signed-in user UPDATE any community post. Here every
-- "tap" on someone else's content goes through a SECURITY DEFINER function
-- that can only change the caller's own entry, and direct writes are limited
-- to safe columns.
-- ============================================================================

-- 1. Community posts -----------------------------------------------------------
ALTER TABLE public.community_posts
  ADD COLUMN IF NOT EXISTS author_role TEXT NOT NULL DEFAULT 'student'
    CHECK (author_role IN ('student', 'teacher')),
  ADD COLUMN IF NOT EXISTS reactions JSONB NOT NULL DEFAULT '{}'::jsonb,
  ADD COLUMN IF NOT EXISTS photo_urls TEXT[] NOT NULL DEFAULT '{}'
    CHECK (cardinality(photo_urls) <= 4),
  ADD COLUMN IF NOT EXISTS tags TEXT[] NOT NULL DEFAULT '{}'
    CHECK (cardinality(tags) <= 10),
  ADD COLUMN IF NOT EXISTS poll_options TEXT[] NOT NULL DEFAULT '{}'
    CHECK (cardinality(poll_options) = 0 OR cardinality(poll_options) BETWEEN 2 AND 4),
  ADD COLUMN IF NOT EXISTS poll_votes JSONB NOT NULL DEFAULT '{}'::jsonb,
  ADD COLUMN IF NOT EXISTS repost_of_id UUID
    REFERENCES public.community_posts(id) ON DELETE SET NULL,
  ADD COLUMN IF NOT EXISTS is_repost BOOLEAN NOT NULL DEFAULT FALSE,
  ADD COLUMN IF NOT EXISTS accepted_comment_id UUID;

-- Titles are now optional; a post needs some content of any kind.
ALTER TABLE public.community_posts
  DROP CONSTRAINT IF EXISTS community_posts_title_check,
  DROP CONSTRAINT IF EXISTS community_posts_body_check,
  DROP CONSTRAINT IF EXISTS community_posts_content_check;
ALTER TABLE public.community_posts
  ADD CONSTRAINT community_posts_content_check CHECK (
    char_length(title) <= 200
    AND char_length(body) <= 5000
    AND (
      char_length(btrim(title || body)) >= 3
      OR cardinality(photo_urls) > 0
      OR is_repost
    )
  );

-- Carry 1.0 likes over as reactions.
UPDATE public.community_posts p
SET reactions = (
  SELECT jsonb_object_agg(u::text, 'like') FROM unnest(p.liked_by_user_ids) AS u
)
WHERE cardinality(p.liked_by_user_ids) > 0 AND p.reactions = '{}'::jsonb;

CREATE INDEX IF NOT EXISTS idx_community_posts_created
  ON public.community_posts (created_at DESC);
CREATE INDEX IF NOT EXISTS idx_community_posts_tags
  ON public.community_posts USING GIN (tags);

DROP POLICY IF EXISTS community_posts_update_authenticated ON public.community_posts;
DROP POLICY IF EXISTS community_posts_update_own ON public.community_posts;
CREATE POLICY community_posts_update_own
  ON public.community_posts
  FOR UPDATE
  TO authenticated
  USING ((SELECT auth.uid()) = author_id)
  WITH CHECK ((SELECT auth.uid()) = author_id);

-- Authors cannot forge their own reactions, votes, saves or comment counts.
REVOKE INSERT, UPDATE ON public.community_posts FROM anon, authenticated;
GRANT INSERT (
  id, author_id, author_name, author_university, author_role, category, title,
  body, photo_urls, tags, poll_options, repost_of_id, is_repost, created_at
) ON public.community_posts TO authenticated;
GRANT UPDATE (title, body, category, tags, photo_urls, accepted_comment_id)
  ON public.community_posts TO authenticated;

-- 2. Comments: replies and votes --------------------------------------------------
ALTER TABLE public.comments
  ADD COLUMN IF NOT EXISTS parent_id UUID
    REFERENCES public.comments(id) ON DELETE CASCADE,
  ADD COLUMN IF NOT EXISTS author_role TEXT NOT NULL DEFAULT 'student'
    CHECK (author_role IN ('student', 'teacher')),
  ADD COLUMN IF NOT EXISTS votes JSONB NOT NULL DEFAULT '{}'::jsonb;

REVOKE INSERT, UPDATE ON public.comments FROM anon, authenticated;
GRANT INSERT (id, post_id, parent_id, author_id, author_name, author_role, body, created_at)
  ON public.comments TO authenticated;

-- 3. In-app notifications for social activity -----------------------------------------
CREATE OR REPLACE FUNCTION public.notify_social(
  p_user_id UUID,
  p_title TEXT,
  p_body TEXT,
  p_route TEXT
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  IF p_user_id IS NULL OR p_user_id = auth.uid() THEN
    RETURN;
  END IF;
  -- Do not repeat an unread notification (e.g. someone toggling a reaction).
  IF EXISTS (
    SELECT 1 FROM public.notifications n
    WHERE n.user_id = p_user_id
      AND n.is_read = FALSE
      AND n.title = left(p_title, 180)
      AND n.target_route IS NOT DISTINCT FROM p_route
  ) THEN
    RETURN;
  END IF;
  INSERT INTO public.notifications (user_id, category, title, body, target_route)
  VALUES (
    p_user_id,
    'community',
    left(p_title, 180),
    left(COALESCE(NULLIF(btrim(p_body), ''), 'Tap to open'), 300),
    p_route
  );
END;
$$;

CREATE OR REPLACE FUNCTION public.my_display_name()
RETURNS TEXT
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT COALESCE(
    (SELECT d.display_name FROM public.student_directory d WHERE d.user_id = auth.uid()),
    'Someone'
  );
$$;

CREATE OR REPLACE FUNCTION public.on_comment_change()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_post_id UUID := COALESCE(NEW.post_id, OLD.post_id);
  v_author UUID;
  v_parent_author UUID;
BEGIN
  UPDATE public.community_posts
  SET comment_count = (SELECT count(*) FROM public.comments c WHERE c.post_id = v_post_id)
  WHERE id = v_post_id
  RETURNING author_id INTO v_author;

  IF TG_OP = 'INSERT' THEN
    IF NEW.parent_id IS NOT NULL THEN
      SELECT c.author_id INTO v_parent_author FROM public.comments c WHERE c.id = NEW.parent_id;
      PERFORM public.notify_social(
        v_parent_author, NEW.author_name || ' replied to you', NEW.body,
        '/community/post/' || v_post_id
      );
    END IF;
    IF v_author IS DISTINCT FROM v_parent_author THEN
      PERFORM public.notify_social(
        v_author, NEW.author_name || ' commented on your post', NEW.body,
        '/community/post/' || v_post_id
      );
    END IF;
  END IF;
  RETURN NULL;
END;
$$;

DROP TRIGGER IF EXISTS trg_comment_change ON public.comments;
CREATE TRIGGER trg_comment_change
  AFTER INSERT OR DELETE ON public.comments
  FOR EACH ROW EXECUTE FUNCTION public.on_comment_change();

-- 4. Post and comment interactions ----------------------------------------------------
CREATE OR REPLACE FUNCTION public.react_to_post(p_post_id UUID, p_reaction TEXT)
RETURNS SETOF public.community_posts
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_uid UUID := auth.uid();
  v_post public.community_posts;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'Sign in first' USING ERRCODE = '42501';
  END IF;
  IF p_reaction IS NOT NULL
     AND p_reaction NOT IN ('like', 'love', 'haha', 'wow', 'insightful') THEN
    RAISE EXCEPTION 'Unknown reaction' USING ERRCODE = '22023';
  END IF;

  UPDATE public.community_posts p
  SET
    reactions = CASE
      WHEN p_reaction IS NULL THEN p.reactions - v_uid::text
      ELSE p.reactions || jsonb_build_object(v_uid::text, p_reaction)
    END,
    liked_by_user_ids = CASE
      WHEN p_reaction IS NULL THEN array_remove(p.liked_by_user_ids, v_uid)
      ELSE array_append(array_remove(p.liked_by_user_ids, v_uid), v_uid)
    END
  WHERE p.id = p_post_id
  RETURNING * INTO v_post;

  IF v_post.id IS NULL THEN
    RETURN;
  END IF;
  IF p_reaction IS NOT NULL THEN
    PERFORM public.notify_social(
      v_post.author_id,
      public.my_display_name() || ' reacted to your post',
      COALESCE(NULLIF(btrim(v_post.title), ''), v_post.body),
      '/community/post/' || v_post.id
    );
  END IF;
  RETURN NEXT v_post;
END;
$$;

CREATE OR REPLACE FUNCTION public.toggle_save_post(p_post_id UUID)
RETURNS SETOF public.community_posts
LANGUAGE sql
SECURITY DEFINER
SET search_path = ''
AS $$
  UPDATE public.community_posts p
  SET saved_by_user_ids = CASE
    WHEN auth.uid() = ANY (p.saved_by_user_ids)
      THEN array_remove(p.saved_by_user_ids, auth.uid())
    ELSE array_append(p.saved_by_user_ids, auth.uid())
  END
  WHERE p.id = p_post_id AND auth.uid() IS NOT NULL
  RETURNING p.*;
$$;

CREATE OR REPLACE FUNCTION public.vote_on_poll(p_post_id UUID, p_option INTEGER)
RETURNS SETOF public.community_posts
LANGUAGE sql
SECURITY DEFINER
SET search_path = ''
AS $$
  UPDATE public.community_posts p
  SET poll_votes = p.poll_votes || jsonb_build_object(auth.uid()::text, p_option)
  WHERE p.id = p_post_id
    AND auth.uid() IS NOT NULL
    AND p_option >= 0
    AND p_option < cardinality(p.poll_options)
  RETURNING p.*;
$$;

CREATE OR REPLACE FUNCTION public.vote_on_comment(p_comment_id UUID, p_vote INTEGER)
RETURNS SETOF public.comments
LANGUAGE sql
SECURITY DEFINER
SET search_path = ''
AS $$
  UPDATE public.comments c
  SET votes = CASE
    WHEN p_vote = 0 THEN c.votes - auth.uid()::text
    ELSE c.votes || jsonb_build_object(auth.uid()::text, sign(p_vote)::int)
  END
  WHERE c.id = p_comment_id AND auth.uid() IS NOT NULL
  RETURNING c.*;
$$;

-- 5. Direct messages: replies, reactions, photos, edits, seen ----------------------------
ALTER TABLE public.conversations
  ADD COLUMN IF NOT EXISTS last_message_at TIMESTAMPTZ,
  ADD COLUMN IF NOT EXISTS last_message_sender_id UUID,
  ADD COLUMN IF NOT EXISTS last_read JSONB NOT NULL DEFAULT '{}'::jsonb;

UPDATE public.conversations c
SET last_message_at = m.created_at, last_message_sender_id = m.sender_id
FROM (
  SELECT DISTINCT ON (conversation_id) conversation_id, created_at, sender_id
  FROM public.messages
  ORDER BY conversation_id, created_at DESC
) m
WHERE m.conversation_id = c.id AND c.last_message_at IS NULL;

ALTER TABLE public.messages
  ADD COLUMN IF NOT EXISTS reply_to_id UUID REFERENCES public.messages(id) ON DELETE SET NULL,
  ADD COLUMN IF NOT EXISTS image_url TEXT,
  ADD COLUMN IF NOT EXISTS shared_post_id UUID
    REFERENCES public.community_posts(id) ON DELETE SET NULL,
  ADD COLUMN IF NOT EXISTS reactions JSONB NOT NULL DEFAULT '{}'::jsonb,
  ADD COLUMN IF NOT EXISTS edited_at TIMESTAMPTZ,
  ADD COLUMN IF NOT EXISTS deleted_at TIMESTAMPTZ;

-- Empty text is fine when the message is a photo, a shared post or was deleted.
-- (Content presence on send is checked by the insert trigger below.)
ALTER TABLE public.messages DROP CONSTRAINT IF EXISTS messages_body_check;
ALTER TABLE public.messages
  ADD CONSTRAINT messages_body_check CHECK (char_length(body) <= 2000);

CREATE OR REPLACE FUNCTION public.can_message(p_conversation_id UUID)
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.conversations c
    WHERE c.id = p_conversation_id
      AND auth.uid() IN (c.participant_one_id, c.participant_two_id)
      AND NOT EXISTS (
        SELECT 1 FROM public.user_blocks b
        WHERE (b.blocker_id = c.participant_one_id AND b.blocked_user_id = c.participant_two_id)
           OR (b.blocker_id = c.participant_two_id AND b.blocked_user_id = c.participant_one_id)
      )
  );
$$;

DROP POLICY IF EXISTS messages_sender_insert ON public.messages;
CREATE POLICY messages_sender_insert
  ON public.messages
  FOR INSERT
  TO authenticated
  WITH CHECK (
    (SELECT auth.uid()) = sender_id AND public.can_message(conversation_id)
  );

DROP POLICY IF EXISTS messages_sender_update ON public.messages;
CREATE POLICY messages_sender_update
  ON public.messages
  FOR UPDATE
  TO authenticated
  USING ((SELECT auth.uid()) = sender_id AND deleted_at IS NULL)
  WITH CHECK ((SELECT auth.uid()) = sender_id);

REVOKE INSERT, UPDATE ON public.messages FROM anon, authenticated;
GRANT INSERT (
  id, conversation_id, sender_id, sender_name, sender_role, sender_student_id,
  sender_department, body, reply_to_id, image_url, shared_post_id, created_at
) ON public.messages TO authenticated;
GRANT UPDATE (body, image_url, shared_post_id, edited_at, deleted_at)
  ON public.messages TO authenticated;

CREATE OR REPLACE FUNCTION public.on_message_insert()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  IF btrim(NEW.body) = '' AND NEW.image_url IS NULL AND NEW.shared_post_id IS NULL THEN
    RAISE EXCEPTION 'Message is empty' USING ERRCODE = '23514';
  END IF;
  UPDATE public.conversations
  SET
    last_message_preview = left(CASE
      WHEN btrim(NEW.body) <> '' THEN NEW.body
      WHEN NEW.image_url IS NOT NULL THEN 'Sent a photo'
      ELSE 'Shared a post'
    END, 200),
    last_message_at = NOW(),
    last_message_sender_id = NEW.sender_id,
    last_read = last_read || jsonb_build_object(NEW.sender_id::text, NOW())
  WHERE id = NEW.conversation_id;
  RETURN NULL;
END;
$$;

DROP TRIGGER IF EXISTS trg_message_insert ON public.messages;
CREATE TRIGGER trg_message_insert
  AFTER INSERT ON public.messages
  FOR EACH ROW EXECUTE FUNCTION public.on_message_insert();

-- The inbox must not keep showing text that was edited or deleted.
CREATE OR REPLACE FUNCTION public.on_message_changed()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  UPDATE public.conversations c
  SET last_message_preview = CASE
    WHEN NEW.deleted_at IS NOT NULL THEN 'Message deleted'
    ELSE left(NEW.body, 200)
  END
  WHERE c.id = NEW.conversation_id
    AND NOT EXISTS (
      SELECT 1 FROM public.messages m
      WHERE m.conversation_id = NEW.conversation_id AND m.created_at > NEW.created_at
    );
  RETURN NULL;
END;
$$;

DROP TRIGGER IF EXISTS trg_message_changed ON public.messages;
CREATE TRIGGER trg_message_changed
  AFTER UPDATE OF body, deleted_at ON public.messages
  FOR EACH ROW EXECUTE FUNCTION public.on_message_changed();

CREATE OR REPLACE FUNCTION public.mark_conversation_read(p_conversation_id UUID)
RETURNS VOID
LANGUAGE sql
SECURITY DEFINER
SET search_path = ''
AS $$
  UPDATE public.conversations c
  SET last_read = c.last_read || jsonb_build_object(auth.uid()::text, NOW())
  WHERE c.id = p_conversation_id
    AND auth.uid() IN (c.participant_one_id, c.participant_two_id);
$$;

CREATE OR REPLACE FUNCTION public.react_to_message(p_message_id UUID, p_emoji TEXT)
RETURNS SETOF public.messages
LANGUAGE sql
SECURITY DEFINER
SET search_path = ''
AS $$
  UPDATE public.messages m
  SET reactions = CASE
    WHEN p_emoji IS NULL THEN m.reactions - auth.uid()::text
    ELSE m.reactions || jsonb_build_object(auth.uid()::text, left(p_emoji, 8))
  END
  WHERE m.id = p_message_id
    AND m.deleted_at IS NULL
    AND public.can_message(m.conversation_id)
  RETURNING m.*;
$$;

-- 6. Follows ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.follows (
  follower_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  followee_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  PRIMARY KEY (follower_id, followee_id),
  CONSTRAINT chk_no_self_follow CHECK (follower_id <> followee_id)
);
CREATE INDEX IF NOT EXISTS idx_follows_followee ON public.follows (followee_id);
ALTER TABLE public.follows ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS follows_select ON public.follows;
CREATE POLICY follows_select ON public.follows
  FOR SELECT TO authenticated USING (TRUE);
DROP POLICY IF EXISTS follows_insert_own ON public.follows;
CREATE POLICY follows_insert_own ON public.follows
  FOR INSERT TO authenticated WITH CHECK ((SELECT auth.uid()) = follower_id);
DROP POLICY IF EXISTS follows_delete_own ON public.follows;
CREATE POLICY follows_delete_own ON public.follows
  FOR DELETE TO authenticated USING ((SELECT auth.uid()) = follower_id);

CREATE OR REPLACE FUNCTION public.on_follow()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  PERFORM public.notify_social(
    NEW.followee_id,
    public.my_display_name() || ' started following you',
    'See their profile',
    '/people/' || NEW.follower_id
  );
  RETURN NULL;
END;
$$;
DROP TRIGGER IF EXISTS trg_follow ON public.follows;
CREATE TRIGGER trg_follow AFTER INSERT ON public.follows
  FOR EACH ROW EXECUTE FUNCTION public.on_follow();

-- 7. Stories (24 hours, times always set by the server) -----------------------------------
CREATE TABLE IF NOT EXISTS public.stories (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  author_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  author_name TEXT NOT NULL,
  body TEXT NOT NULL DEFAULT '' CHECK (char_length(body) <= 280),
  ink SMALLINT NOT NULL DEFAULT 0,
  image_url TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  expires_at TIMESTAMPTZ NOT NULL DEFAULT NOW() + INTERVAL '24 hours',
  CONSTRAINT chk_story_content CHECK (btrim(body) <> '' OR image_url IS NOT NULL)
);
CREATE INDEX IF NOT EXISTS idx_stories_expiry ON public.stories (expires_at);
ALTER TABLE public.stories ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS stories_select_live ON public.stories;
CREATE POLICY stories_select_live ON public.stories
  FOR SELECT TO authenticated USING (expires_at > NOW());
DROP POLICY IF EXISTS stories_insert_own ON public.stories;
CREATE POLICY stories_insert_own ON public.stories
  FOR INSERT TO authenticated WITH CHECK ((SELECT auth.uid()) = author_id);
DROP POLICY IF EXISTS stories_delete_own ON public.stories;
CREATE POLICY stories_delete_own ON public.stories
  FOR DELETE TO authenticated USING ((SELECT auth.uid()) = author_id);

-- 8. Spaces: servers with channels ---------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.spaces (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name TEXT NOT NULL CHECK (char_length(btrim(name)) BETWEEN 2 AND 60),
  description TEXT NOT NULL DEFAULT '' CHECK (char_length(description) <= 300),
  emoji TEXT NOT NULL DEFAULT '📚' CHECK (char_length(emoji) <= 8),
  ink SMALLINT NOT NULL DEFAULT 0,
  owner_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  owner_name TEXT NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE TABLE IF NOT EXISTS public.space_members (
  space_id UUID NOT NULL REFERENCES public.spaces(id) ON DELETE CASCADE,
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  user_name TEXT NOT NULL,
  joined_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  PRIMARY KEY (space_id, user_id)
);
CREATE TABLE IF NOT EXISTS public.space_channels (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  space_id UUID NOT NULL REFERENCES public.spaces(id) ON DELETE CASCADE,
  name TEXT NOT NULL CHECK (name ~ '^[a-z0-9][a-z0-9-]{0,39}$'),
  topic TEXT NOT NULL DEFAULT '' CHECK (char_length(topic) <= 200),
  position INTEGER NOT NULL DEFAULT 0,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE (space_id, name)
);
CREATE TABLE IF NOT EXISTS public.space_messages (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  channel_id UUID NOT NULL REFERENCES public.space_channels(id) ON DELETE CASCADE,
  sender_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  sender_name TEXT NOT NULL,
  sender_role TEXT NOT NULL DEFAULT 'student' CHECK (sender_role IN ('student', 'teacher')),
  body TEXT NOT NULL DEFAULT '' CHECK (char_length(body) <= 2000),
  reply_to_id UUID REFERENCES public.space_messages(id) ON DELETE SET NULL,
  image_url TEXT,
  shared_post_id UUID REFERENCES public.community_posts(id) ON DELETE SET NULL,
  reactions JSONB NOT NULL DEFAULT '{}'::jsonb,
  edited_at TIMESTAMPTZ,
  deleted_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_space_messages_channel
  ON public.space_messages (channel_id, created_at);
CREATE INDEX IF NOT EXISTS idx_space_members_user ON public.space_members (user_id);

ALTER TABLE public.spaces ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.space_members ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.space_channels ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.space_messages ENABLE ROW LEVEL SECURITY;

CREATE OR REPLACE FUNCTION public.is_channel_member(p_channel_id UUID)
RETURNS BOOLEAN
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.space_channels ch
    JOIN public.space_members m ON m.space_id = ch.space_id
    WHERE ch.id = p_channel_id AND m.user_id = auth.uid()
  );
$$;

CREATE OR REPLACE FUNCTION public.owns_space(p_space_id UUID)
RETURNS BOOLEAN
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.spaces s WHERE s.id = p_space_id AND s.owner_id = auth.uid()
  );
$$;

DROP POLICY IF EXISTS spaces_select ON public.spaces;
CREATE POLICY spaces_select ON public.spaces
  FOR SELECT TO authenticated USING (TRUE);
DROP POLICY IF EXISTS spaces_owner_write ON public.spaces;
CREATE POLICY spaces_owner_write ON public.spaces
  FOR ALL TO authenticated
  USING ((SELECT auth.uid()) = owner_id)
  WITH CHECK ((SELECT auth.uid()) = owner_id);

DROP POLICY IF EXISTS space_members_select ON public.space_members;
CREATE POLICY space_members_select ON public.space_members
  FOR SELECT TO authenticated USING (TRUE);
DROP POLICY IF EXISTS space_members_join ON public.space_members;
CREATE POLICY space_members_join ON public.space_members
  FOR INSERT TO authenticated WITH CHECK ((SELECT auth.uid()) = user_id);
DROP POLICY IF EXISTS space_members_leave ON public.space_members;
CREATE POLICY space_members_leave ON public.space_members
  FOR DELETE TO authenticated
  USING ((SELECT auth.uid()) = user_id OR public.owns_space(space_id));

DROP POLICY IF EXISTS space_channels_select ON public.space_channels;
CREATE POLICY space_channels_select ON public.space_channels
  FOR SELECT TO authenticated USING (TRUE);
DROP POLICY IF EXISTS space_channels_owner_write ON public.space_channels;
CREATE POLICY space_channels_owner_write ON public.space_channels
  FOR ALL TO authenticated
  USING (public.owns_space(space_id))
  WITH CHECK (public.owns_space(space_id));

DROP POLICY IF EXISTS space_messages_select ON public.space_messages;
CREATE POLICY space_messages_select ON public.space_messages
  FOR SELECT TO authenticated USING (public.is_channel_member(channel_id));
DROP POLICY IF EXISTS space_messages_insert ON public.space_messages;
CREATE POLICY space_messages_insert ON public.space_messages
  FOR INSERT TO authenticated
  WITH CHECK (
    (SELECT auth.uid()) = sender_id
    AND public.is_channel_member(channel_id)
    AND (btrim(body) <> '' OR image_url IS NOT NULL OR shared_post_id IS NOT NULL)
  );
DROP POLICY IF EXISTS space_messages_update_own ON public.space_messages;
CREATE POLICY space_messages_update_own ON public.space_messages
  FOR UPDATE TO authenticated
  USING ((SELECT auth.uid()) = sender_id AND deleted_at IS NULL)
  WITH CHECK ((SELECT auth.uid()) = sender_id);

CREATE OR REPLACE FUNCTION public.on_space_created()
RETURNS TRIGGER
LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $$
BEGIN
  INSERT INTO public.space_members (space_id, user_id, user_name)
  VALUES (NEW.id, NEW.owner_id, NEW.owner_name)
  ON CONFLICT DO NOTHING;
  INSERT INTO public.space_channels (space_id, name, topic, position)
  VALUES
    (NEW.id, 'general', 'Say hello and share news', 0),
    (NEW.id, 'doubts', 'Ask anything, no question is too small', 1),
    (NEW.id, 'resources', 'Notes, links and past papers', 2)
  ON CONFLICT DO NOTHING;
  RETURN NULL;
END;
$$;
DROP TRIGGER IF EXISTS trg_space_created ON public.spaces;
CREATE TRIGGER trg_space_created AFTER INSERT ON public.spaces
  FOR EACH ROW EXECUTE FUNCTION public.on_space_created();

CREATE OR REPLACE FUNCTION public.react_to_space_message(p_message_id UUID, p_emoji TEXT)
RETURNS SETOF public.space_messages
LANGUAGE sql SECURITY DEFINER SET search_path = ''
AS $$
  UPDATE public.space_messages m
  SET reactions = CASE
    WHEN p_emoji IS NULL THEN m.reactions - auth.uid()::text
    ELSE m.reactions || jsonb_build_object(auth.uid()::text, left(p_emoji, 8))
  END
  WHERE m.id = p_message_id
    AND m.deleted_at IS NULL
    AND public.is_channel_member(m.channel_id)
  RETURNING m.*;
$$;

-- The sender can delete their message; the space owner can moderate any.
CREATE OR REPLACE FUNCTION public.delete_space_message(p_message_id UUID)
RETURNS VOID
LANGUAGE sql SECURITY DEFINER SET search_path = ''
AS $$
  UPDATE public.space_messages m
  SET body = '', image_url = NULL, shared_post_id = NULL,
      reactions = '{}'::jsonb, deleted_at = NOW()
  FROM public.space_channels ch
  WHERE m.id = p_message_id
    AND ch.id = m.channel_id
    AND (m.sender_id = auth.uid() OR public.owns_space(ch.space_id));
$$;

-- 9. Bites: one idea per swipe ------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.bites (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  author_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  author_name TEXT NOT NULL,
  subject TEXT NOT NULL CHECK (char_length(btrim(subject)) BETWEEN 2 AND 60),
  hook TEXT NOT NULL CHECK (char_length(btrim(hook)) BETWEEN 3 AND 160),
  reveal TEXT NOT NULL CHECK (char_length(btrim(reveal)) BETWEEN 3 AND 600),
  ink SMALLINT NOT NULL DEFAULT 0,
  liked_by UUID[] NOT NULL DEFAULT '{}',
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_bites_created ON public.bites (created_at DESC);
ALTER TABLE public.bites ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS bites_select ON public.bites;
CREATE POLICY bites_select ON public.bites FOR SELECT TO authenticated USING (TRUE);
DROP POLICY IF EXISTS bites_insert_own ON public.bites;
CREATE POLICY bites_insert_own ON public.bites
  FOR INSERT TO authenticated WITH CHECK ((SELECT auth.uid()) = author_id);
DROP POLICY IF EXISTS bites_delete_own ON public.bites;
CREATE POLICY bites_delete_own ON public.bites
  FOR DELETE TO authenticated USING ((SELECT auth.uid()) = author_id);

CREATE OR REPLACE FUNCTION public.toggle_bite_like(p_bite_id UUID)
RETURNS SETOF public.bites
LANGUAGE sql SECURITY DEFINER SET search_path = ''
AS $$
  UPDATE public.bites b
  SET liked_by = CASE
    WHEN auth.uid() = ANY (b.liked_by) THEN array_remove(b.liked_by, auth.uid())
    ELSE array_append(b.liked_by, auth.uid())
  END
  WHERE b.id = p_bite_id AND auth.uid() IS NOT NULL
  RETURNING b.*;
$$;

-- 10. Campus events ------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.campus_events (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  organizer_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  organizer_name TEXT NOT NULL,
  title TEXT NOT NULL CHECK (char_length(btrim(title)) BETWEEN 3 AND 120),
  description TEXT NOT NULL DEFAULT '' CHECK (char_length(description) <= 2000),
  location TEXT NOT NULL CHECK (char_length(btrim(location)) BETWEEN 2 AND 160),
  category TEXT NOT NULL DEFAULT 'social'
    CHECK (category IN ('academic', 'career', 'social', 'sports', 'arts')),
  starts_at TIMESTAMPTZ NOT NULL,
  ends_at TIMESTAMPTZ NOT NULL,
  rsvps JSONB NOT NULL DEFAULT '{}'::jsonb,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  CONSTRAINT chk_event_times CHECK (ends_at > starts_at)
);
CREATE INDEX IF NOT EXISTS idx_campus_events_start ON public.campus_events (starts_at);
ALTER TABLE public.campus_events ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS campus_events_select ON public.campus_events;
CREATE POLICY campus_events_select ON public.campus_events
  FOR SELECT TO authenticated USING (TRUE);
DROP POLICY IF EXISTS campus_events_insert_own ON public.campus_events;
CREATE POLICY campus_events_insert_own ON public.campus_events
  FOR INSERT TO authenticated WITH CHECK ((SELECT auth.uid()) = organizer_id);
DROP POLICY IF EXISTS campus_events_delete_own ON public.campus_events;
CREATE POLICY campus_events_delete_own ON public.campus_events
  FOR DELETE TO authenticated USING ((SELECT auth.uid()) = organizer_id);

CREATE OR REPLACE FUNCTION public.rsvp_event(p_event_id UUID, p_status TEXT)
RETURNS SETOF public.campus_events
LANGUAGE sql SECURITY DEFINER SET search_path = ''
AS $$
  UPDATE public.campus_events e
  SET rsvps = CASE
    WHEN p_status IS NULL THEN e.rsvps - auth.uid()::text
    ELSE e.rsvps || jsonb_build_object(auth.uid()::text, p_status)
  END
  WHERE e.id = p_event_id
    AND auth.uid() IS NOT NULL
    AND (p_status IS NULL OR p_status IN ('going', 'interested'))
  RETURNING e.*;
$$;

-- 11. Column privileges for the new tables ----------------------------------------------------
-- Clients never write reactions, likes, RSVPs or story times directly.
REVOKE ALL ON public.follows, public.stories, public.spaces, public.space_members,
  public.space_channels, public.space_messages, public.bites, public.campus_events
  FROM anon, authenticated;
GRANT SELECT, DELETE ON public.follows, public.stories, public.spaces,
  public.space_members, public.space_channels, public.bites, public.campus_events
  TO authenticated;
GRANT SELECT ON public.space_messages TO authenticated;
GRANT INSERT (follower_id, followee_id) ON public.follows TO authenticated;
GRANT INSERT (id, author_id, author_name, body, ink, image_url) ON public.stories TO authenticated;
GRANT INSERT (id, name, description, emoji, ink, owner_id, owner_name),
      UPDATE (name, description, emoji, ink) ON public.spaces TO authenticated;
GRANT INSERT (space_id, user_id, user_name) ON public.space_members TO authenticated;
GRANT INSERT (id, space_id, name, topic, position), UPDATE (name, topic, position)
  ON public.space_channels TO authenticated;
GRANT INSERT (
  id, channel_id, sender_id, sender_name, sender_role, body, reply_to_id,
  image_url, shared_post_id, created_at
), UPDATE (body, edited_at) ON public.space_messages TO authenticated;
GRANT INSERT (id, author_id, author_name, subject, hook, reveal, ink)
  ON public.bites TO authenticated;
GRANT INSERT (
  id, organizer_id, organizer_name, title, description, location, category,
  starts_at, ends_at
) ON public.campus_events TO authenticated;

-- 12. Function privileges -----------------------------------------------------------------------
REVOKE ALL ON FUNCTION
  public.notify_social(UUID, TEXT, TEXT, TEXT),
  public.my_display_name(),
  public.on_comment_change(),
  public.on_message_insert(),
  public.on_message_changed(),
  public.on_follow(),
  public.on_space_created()
  FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION
  public.react_to_post(UUID, TEXT),
  public.toggle_save_post(UUID),
  public.vote_on_poll(UUID, INTEGER),
  public.vote_on_comment(UUID, INTEGER),
  public.can_message(UUID),
  public.mark_conversation_read(UUID),
  public.react_to_message(UUID, TEXT),
  public.is_channel_member(UUID),
  public.owns_space(UUID),
  public.react_to_space_message(UUID, TEXT),
  public.delete_space_message(UUID),
  public.toggle_bite_like(UUID),
  public.rsvp_event(UUID, TEXT)
  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION
  public.react_to_post(UUID, TEXT),
  public.toggle_save_post(UUID),
  public.vote_on_poll(UUID, INTEGER),
  public.vote_on_comment(UUID, INTEGER),
  public.can_message(UUID),
  public.mark_conversation_read(UUID),
  public.react_to_message(UUID, TEXT),
  public.is_channel_member(UUID),
  public.owns_space(UUID),
  public.react_to_space_message(UUID, TEXT),
  public.delete_space_message(UUID),
  public.toggle_bite_like(UUID),
  public.rsvp_event(UUID, TEXT)
  TO authenticated;

-- 13. Reports can target the new content -----------------------------------------------------------
ALTER TABLE public.content_reports
  DROP CONSTRAINT IF EXISTS content_reports_target_type_check;
ALTER TABLE public.content_reports
  ADD CONSTRAINT content_reports_target_type_check CHECK (
    target_type IN (
      'post', 'comment', 'listing', 'user', 'story', 'bite', 'space', 'event', 'message'
    )
  );

-- 14. Storage for photos in posts, stories and chat -------------------------------------------------
INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES ('social', 'social', TRUE, 5242880, ARRAY['image/jpeg', 'image/png', 'image/webp', 'image/gif'])
ON CONFLICT (id) DO NOTHING;

DROP POLICY IF EXISTS social_photos_public_read ON storage.objects;
CREATE POLICY social_photos_public_read ON storage.objects
  FOR SELECT TO anon, authenticated USING (bucket_id = 'social');
DROP POLICY IF EXISTS social_photos_owner_write ON storage.objects;
CREATE POLICY social_photos_owner_write ON storage.objects
  FOR INSERT TO authenticated
  WITH CHECK (
    bucket_id = 'social'
    AND (storage.foldername(name))[1] = (SELECT auth.uid())::text
  );
DROP POLICY IF EXISTS social_photos_owner_delete ON storage.objects;
CREATE POLICY social_photos_owner_delete ON storage.objects
  FOR DELETE TO authenticated
  USING (
    bucket_id = 'social'
    AND (storage.foldername(name))[1] = (SELECT auth.uid())::text
  );

-- 15. Realtime -------------------------------------------------------------------------------------
DO $$
DECLARE
  v_table TEXT;
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_publication WHERE pubname = 'supabase_realtime') THEN
    RETURN;
  END IF;
  FOREACH v_table IN ARRAY ARRAY['messages', 'conversations', 'space_messages'] LOOP
    IF NOT EXISTS (
      SELECT 1 FROM pg_publication_tables
      WHERE pubname = 'supabase_realtime' AND schemaname = 'public' AND tablename = v_table
    ) THEN
      EXECUTE format('ALTER PUBLICATION supabase_realtime ADD TABLE public.%I', v_table);
    END IF;
  END LOOP;
END;
$$;

-- >>> SEED DATA: supabase/seed.sql
-- Sample international universities seed for UniSphere Phase 2
INSERT INTO public.universities (name, country, city, domain, is_verified)
VALUES
  ('Massachusetts Institute of Technology', 'United States', 'Cambridge', 'mit.edu', TRUE),
  ('Stanford University', 'United States', 'Stanford', 'stanford.edu', TRUE),
  ('University of Oxford', 'United Kingdom', 'Oxford', 'ox.ac.uk', TRUE),
  ('University of Toronto', 'Canada', 'Toronto', 'utoronto.ca', TRUE),
  ('Technical University of Munich', 'Germany', 'Munich', 'tum.de', TRUE),
  ('Indian Institute of Technology Bombay', 'India', 'Mumbai', 'iitb.ac.in', TRUE),
  ('University of Tokyo', 'Japan', 'Tokyo', 'u-tokyo.ac.jp', TRUE),
  ('Seoul National University', 'South Korea', 'Seoul', 'snu.ac.kr', TRUE),
  ('University of Melbourne', 'Australia', 'Melbourne', 'unimelb.edu.au', TRUE),
  ('University of Lagos', 'Nigeria', 'Lagos', 'unilag.edu.ng', TRUE),
  ('University of São Paulo', 'Brazil', 'São Paulo', 'usp.br', TRUE),
  ('National University of Singapore', 'Singapore', 'Singapore', 'nus.edu.sg', TRUE)
ON CONFLICT (domain) DO NOTHING;
