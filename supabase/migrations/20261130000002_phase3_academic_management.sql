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
