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
