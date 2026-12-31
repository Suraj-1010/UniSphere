-- Behaviour and access-control checks for the 2.0 social migration.
-- Run through supabase/tests/run.sh. Any failed check aborts with an error.
\set ON_ERROR_STOP on
\set QUIET on

CREATE FUNCTION pg_temp.check(ok BOOLEAN, label TEXT) RETURNS VOID LANGUAGE plpgsql AS $$
BEGIN
  IF ok IS NOT TRUE THEN RAISE EXCEPTION 'FAILED: %', label; END IF;
  RAISE NOTICE 'ok: %', label;
END $$;
-- True when the statement is refused (error) or touches no row.
CREATE FUNCTION pg_temp.refused(stmt TEXT) RETURNS BOOLEAN LANGUAGE plpgsql AS $$
DECLARE n BIGINT;
BEGIN
  EXECUTE stmt;
  GET DIAGNOSTICS n = ROW_COUNT;
  RETURN n = 0;
EXCEPTION WHEN insufficient_privilege OR check_violation OR invalid_parameter_value THEN
  RETURN TRUE;
END $$;
CREATE FUNCTION pg_temp.login(uid TEXT) RETURNS VOID LANGUAGE sql AS
  $$ SELECT set_config('request.jwt.claim.sub', uid, FALSE) $$;

INSERT INTO auth.users (id, email, raw_user_meta_data) VALUES
  ('00000000-0000-0000-0000-00000000000a', 'ana@example.edu', '{"full_name":"Ana"}'),
  ('00000000-0000-0000-0000-00000000000b', 'ben@example.edu', '{"full_name":"Ben"}'),
  ('00000000-0000-0000-0000-00000000000c', 'cy@example.edu', '{"full_name":"Cy"}');

SET ROLE authenticated;

-- Posts ------------------------------------------------------------------------
SELECT pg_temp.login('00000000-0000-0000-0000-00000000000a') \g /dev/null
INSERT INTO community_posts (id, author_id, author_name, category, title, body, poll_options)
VALUES ('10000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-00000000000a',
        'Ana', 'questions', '', 'Which day for the study group?', ARRAY['Mon', 'Tue']);
SELECT pg_temp.check(pg_temp.refused($$INSERT INTO community_posts (author_id, author_name, category, title, body, reactions)
  VALUES ('00000000-0000-0000-0000-00000000000a','Ana','questions','x','forged post','{"x":"like"}')$$),
  'author cannot forge reactions on insert');
SELECT pg_temp.check(pg_temp.refused($$INSERT INTO community_posts (author_id, author_name, category, title, body)
  VALUES ('00000000-0000-0000-0000-00000000000a','Ana','questions','','')$$), 'empty post refused');

SELECT pg_temp.login('00000000-0000-0000-0000-00000000000b') \g /dev/null
SELECT pg_temp.check(pg_temp.refused($$UPDATE community_posts SET body = 'hacked'$$),
  'cannot edit someone else''s post');
SELECT pg_temp.check((SELECT reactions->>'00000000-0000-0000-0000-00000000000b' = 'love'
  FROM react_to_post('10000000-0000-0000-0000-000000000001', 'love')), 'reaction is stored');
SELECT pg_temp.check((SELECT reactions = '{}'::jsonb AND cardinality(liked_by_user_ids) = 0
  FROM react_to_post('10000000-0000-0000-0000-000000000001', NULL)), 'reaction is removed');
SELECT pg_temp.check(pg_temp.refused($$SELECT * FROM react_to_post('10000000-0000-0000-0000-000000000001', 'rage')$$),
  'unknown reaction refused');
SELECT pg_temp.check((SELECT poll_votes->>'00000000-0000-0000-0000-00000000000b' = '1'
  FROM vote_on_poll('10000000-0000-0000-0000-000000000001', 1)), 'poll vote is stored');
SELECT pg_temp.check(pg_temp.refused($$SELECT * FROM vote_on_poll('10000000-0000-0000-0000-000000000001', 7)$$),
  'out-of-range poll option refused');
SELECT pg_temp.check((SELECT cardinality(saved_by_user_ids) = 1
  FROM toggle_save_post('10000000-0000-0000-0000-000000000001')), 'save toggles on');
SELECT pg_temp.check(pg_temp.refused($$UPDATE community_posts SET accepted_comment_id = gen_random_uuid()$$),
  'only the asker can accept an answer');

-- Comments -----------------------------------------------------------------------
INSERT INTO comments (id, post_id, author_id, author_name, body) VALUES
  ('20000000-0000-0000-0000-000000000001', '10000000-0000-0000-0000-000000000001',
   '00000000-0000-0000-0000-00000000000b', 'Ben', 'Tuesday works');
SELECT pg_temp.check((SELECT comment_count = 1 FROM community_posts), 'comment count follows inserts');
SELECT pg_temp.check((SELECT votes->>'00000000-0000-0000-0000-00000000000b' = '1'
  FROM vote_on_comment('20000000-0000-0000-0000-000000000001', 99)), 'vote is clamped to one');
SELECT pg_temp.login('00000000-0000-0000-0000-00000000000a') \g /dev/null
SELECT pg_temp.check((SELECT count(*) = 2 FROM notifications), 'author was told about reaction and comment');
UPDATE community_posts SET accepted_comment_id = '20000000-0000-0000-0000-000000000001';
SELECT pg_temp.check((SELECT accepted_comment_id IS NOT NULL FROM community_posts), 'asker accepts an answer');
SELECT pg_temp.check(pg_temp.refused(
  $$SELECT notify_social('00000000-0000-0000-0000-00000000000b', 'spam', 'spam', '/')$$),
  'clients cannot send notifications directly');

-- Direct messages -----------------------------------------------------------------
INSERT INTO conversations (id, participant_one_id, participant_one_name, participant_two_id, participant_two_name)
VALUES ('30000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-00000000000a', 'Ana',
        '00000000-0000-0000-0000-00000000000b', 'Ben');
INSERT INTO messages (id, conversation_id, sender_id, sender_name, body) VALUES
  ('40000000-0000-0000-0000-000000000001', '30000000-0000-0000-0000-000000000001',
   '00000000-0000-0000-0000-00000000000a', 'Ana', 'Hi Ben');
SELECT pg_temp.check((SELECT last_message_preview = 'Hi Ben'
  AND last_message_sender_id = '00000000-0000-0000-0000-00000000000a' FROM conversations), 'preview is updated');
SELECT pg_temp.check(pg_temp.refused($$INSERT INTO messages (conversation_id, sender_id, sender_name, body)
  VALUES ('30000000-0000-0000-0000-000000000001','00000000-0000-0000-0000-00000000000a','Ana','  ')$$),
  'blank message refused');

SELECT pg_temp.login('00000000-0000-0000-0000-00000000000c') \g /dev/null
SELECT pg_temp.check((SELECT count(*) = 0 FROM messages), 'outsiders cannot read messages');
SELECT pg_temp.check(pg_temp.refused($$SELECT * FROM react_to_message('40000000-0000-0000-0000-000000000001', 'x')$$),
  'outsiders cannot react');
SELECT pg_temp.check(pg_temp.refused($$INSERT INTO messages (conversation_id, sender_id, sender_name, body)
  VALUES ('30000000-0000-0000-0000-000000000001','00000000-0000-0000-0000-00000000000c','Cy','hey')$$),
  'outsiders cannot send');

SELECT pg_temp.login('00000000-0000-0000-0000-00000000000b') \g /dev/null
SELECT pg_temp.check(pg_temp.refused($$UPDATE messages SET body = 'edited by peer'$$), 'cannot edit a peer''s message');
SELECT pg_temp.check((SELECT reactions->>'00000000-0000-0000-0000-00000000000b' = '👍'
  FROM react_to_message('40000000-0000-0000-0000-000000000001', '👍')), 'peer can react');
SELECT mark_conversation_read('30000000-0000-0000-0000-000000000001') \g /dev/null
SELECT pg_temp.check((SELECT last_read ? '00000000-0000-0000-0000-00000000000b' FROM conversations), 'read receipt stored');
INSERT INTO user_blocks (blocker_id, blocked_user_id, blocked_user_name)
VALUES ('00000000-0000-0000-0000-00000000000b', '00000000-0000-0000-0000-00000000000a', 'Ana');
SELECT pg_temp.login('00000000-0000-0000-0000-00000000000a') \g /dev/null
SELECT pg_temp.check(pg_temp.refused($$INSERT INTO messages (conversation_id, sender_id, sender_name, body)
  VALUES ('30000000-0000-0000-0000-000000000001','00000000-0000-0000-0000-00000000000a','Ana','still there?')$$),
  'a blocked person cannot message');
UPDATE messages SET body = '', deleted_at = NOW() WHERE id = '40000000-0000-0000-0000-000000000001';
SELECT pg_temp.check((SELECT deleted_at IS NOT NULL FROM messages), 'sender can delete own message');
SELECT pg_temp.check((SELECT last_message_preview = 'Message deleted' FROM conversations),
  'inbox preview forgets deleted text');

-- Follows and stories ----------------------------------------------------------------
INSERT INTO follows (follower_id, followee_id)
VALUES ('00000000-0000-0000-0000-00000000000a', '00000000-0000-0000-0000-00000000000c');
SELECT pg_temp.check(pg_temp.refused($$INSERT INTO follows (follower_id, followee_id)
  VALUES ('00000000-0000-0000-0000-00000000000c','00000000-0000-0000-0000-00000000000a')$$),
  'cannot follow on someone''s behalf');
INSERT INTO stories (author_id, author_name, body)
VALUES ('00000000-0000-0000-0000-00000000000a', 'Ana', 'Exam week!');
SELECT pg_temp.check(pg_temp.refused($$INSERT INTO stories (author_id, author_name, body, expires_at)
  VALUES ('00000000-0000-0000-0000-00000000000a','Ana','forever', NOW() + INTERVAL '9 years')$$),
  'story lifetime cannot be extended');
RESET ROLE;
UPDATE stories SET expires_at = NOW() - INTERVAL '1 minute';
SET ROLE authenticated;
SELECT pg_temp.check((SELECT count(*) = 0 FROM stories), 'expired stories disappear');

-- Spaces -------------------------------------------------------------------------------
INSERT INTO spaces (id, name, owner_id, owner_name)
VALUES ('50000000-0000-0000-0000-000000000001', 'CS 2nd Year', '00000000-0000-0000-0000-00000000000a', 'Ana');
SELECT pg_temp.check((SELECT count(*) = 3 FROM space_channels), 'default channels are created');
SELECT pg_temp.check((SELECT count(*) = 1 FROM space_members), 'owner joins automatically');
SELECT pg_temp.login('00000000-0000-0000-0000-00000000000b') \g /dev/null
SELECT pg_temp.check(pg_temp.refused($$INSERT INTO space_messages (channel_id, sender_id, sender_name, body)
  SELECT id, '00000000-0000-0000-0000-00000000000b', 'Ben', 'hi' FROM space_channels LIMIT 1$$),
  'must join before posting');
SELECT pg_temp.check(pg_temp.refused($$INSERT INTO space_channels (space_id, name)
  VALUES ('50000000-0000-0000-0000-000000000001', 'mine')$$), 'only the owner adds channels');
INSERT INTO space_members (space_id, user_id, user_name)
VALUES ('50000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-00000000000b', 'Ben');
INSERT INTO space_messages (id, channel_id, sender_id, sender_name, body)
SELECT '60000000-0000-0000-0000-000000000001', id, '00000000-0000-0000-0000-00000000000b', 'Ben', 'hi all'
FROM space_channels WHERE name = 'general';
SELECT pg_temp.login('00000000-0000-0000-0000-00000000000c') \g /dev/null
SELECT pg_temp.check((SELECT count(*) = 0 FROM space_messages), 'non-members cannot read channels');
SELECT delete_space_message('60000000-0000-0000-0000-000000000001') \g /dev/null
SELECT pg_temp.login('00000000-0000-0000-0000-00000000000b') \g /dev/null
SELECT pg_temp.check((SELECT deleted_at IS NULL FROM space_messages), 'strangers cannot delete messages');
SELECT pg_temp.login('00000000-0000-0000-0000-00000000000a') \g /dev/null
SELECT delete_space_message('60000000-0000-0000-0000-000000000001') \g /dev/null
SELECT pg_temp.check((SELECT deleted_at IS NOT NULL AND body = '' FROM space_messages), 'owner can moderate');

-- Bites and events ------------------------------------------------------------------------
INSERT INTO bites (id, author_id, author_name, subject, hook, reveal)
VALUES ('70000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-00000000000a', 'Ana', 'Physics', 'Why is the sky blue?', 'Rayleigh scattering');
SELECT pg_temp.check((SELECT cardinality(liked_by) = 1 FROM toggle_bite_like('70000000-0000-0000-0000-000000000001')), 'bite like on');
SELECT pg_temp.check((SELECT cardinality(liked_by) = 0 FROM toggle_bite_like('70000000-0000-0000-0000-000000000001')), 'bite like off');
INSERT INTO campus_events (id, organizer_id, organizer_name, title, location, starts_at, ends_at)
VALUES ('80000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-00000000000a', 'Ana', 'Hack night', 'Lab 3', NOW(), NOW() + INTERVAL '2 hours');
SELECT pg_temp.check((SELECT rsvps->>'00000000-0000-0000-0000-00000000000a' = 'going'
  FROM rsvp_event('80000000-0000-0000-0000-000000000001', 'going')), 'rsvp is stored');
SELECT pg_temp.check(pg_temp.refused($$SELECT * FROM rsvp_event('80000000-0000-0000-0000-000000000001', 'maybe')$$), 'unknown rsvp refused');

-- Signed-out visitors see nothing --------------------------------------------------------------
RESET ROLE;
SET ROLE anon;
SELECT pg_temp.login('') \g /dev/null
SELECT pg_temp.check(pg_temp.refused($$SELECT * FROM spaces$$), 'anon cannot read spaces');
SELECT pg_temp.check(pg_temp.refused($$SELECT * FROM react_to_post('10000000-0000-0000-0000-000000000001','like')$$), 'anon cannot react');
RESET ROLE;
\echo 'All database checks passed.'
