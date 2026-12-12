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
