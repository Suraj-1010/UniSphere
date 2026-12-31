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
