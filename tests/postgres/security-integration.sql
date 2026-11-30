\set ON_ERROR_STOP on

-- Test-only invoker helper. The SQL passed to it executes with the caller's
-- current role, JWT subject and RLS policies; this is not SECURITY DEFINER.
CREATE OR REPLACE FUNCTION public.test_expect_sqlstate(
  p_statement text,
  p_expected_states text[]
)
RETURNS void
LANGUAGE plpgsql
SET search_path = ''
AS $test$
DECLARE
  v_state text;
BEGIN
  BEGIN
    EXECUTE p_statement;
  EXCEPTION WHEN OTHERS THEN
    GET STACKED DIAGNOSTICS v_state = RETURNED_SQLSTATE;
    IF v_state = ANY (p_expected_states) THEN
      RETURN;
    END IF;
    RAISE EXCEPTION 'Unexpected SQLSTATE % for statement: %', v_state, p_statement;
  END;

  RAISE EXCEPTION 'Expected statement to fail but it succeeded: %', p_statement;
END;
$test$;

GRANT EXECUTE ON FUNCTION public.test_expect_sqlstate(text, text[])
  TO authenticated;

-- Ensure no SECURITY DEFINER application function is executable by anon or
-- exposed with an inherited/default search_path.
DO $secdef_acl$
DECLARE
  function_row RECORD;
BEGIN
  FOR function_row IN
    SELECT
      proc_row.oid,
      proc_row.oid::regprocedure::text AS signature,
      proc_row.proconfig
    FROM pg_catalog.pg_proc AS proc_row
    JOIN pg_catalog.pg_namespace AS namespace_row
      ON namespace_row.oid = proc_row.pronamespace
    WHERE namespace_row.nspname = 'public'
      AND proc_row.prosecdef
      AND proc_row.proname <> 'get_visible_profile'
  LOOP
    IF pg_catalog.has_function_privilege('anon', function_row.oid, 'EXECUTE') THEN
      RAISE EXCEPTION 'anon/PUBLIC can execute SECURITY DEFINER function %', function_row.signature;
    END IF;

    IF NOT EXISTS (
      SELECT 1
      FROM pg_catalog.unnest(
        COALESCE(function_row.proconfig, ARRAY[]::text[])
      ) AS setting
      WHERE setting LIKE 'search_path=%'
    ) THEN
      RAISE EXCEPTION 'SECURITY DEFINER function % has no pinned search_path', function_row.signature;
    END IF;
  END LOOP;
END;
$secdef_acl$;

-- Anonymous sessions can discover only public catalog rows and cannot call
-- authenticated RPCs that expose private membership or leaderboard data.
BEGIN;
SET LOCAL ROLE anon;
SELECT pg_catalog.set_config('request.jwt.claim.sub', '', true);

DO $anonymous$
DECLARE
  v_rows integer;
BEGIN
  SELECT COUNT(*) INTO v_rows
  FROM public.challenges
  WHERE visibility = 'private';

  IF v_rows <> 0 THEN
    RAISE EXCEPTION 'Anonymous role read private challenge rows';
  END IF;

  BEGIN
    PERFORM * FROM public.get_challenge_leaderboard(
      '10000000-0000-0000-0000-000000000002'::uuid
    );
  EXCEPTION WHEN insufficient_privilege THEN
    RETURN;
  END;

  RAISE EXCEPTION 'Anonymous role executed an authenticated leaderboard RPC';
END;
$anonymous$;
COMMIT;

-- Five independent auth identities. The real auth.users trigger creates the
-- profile rows, as it would in Supabase.
INSERT INTO auth.users (id, email, raw_user_meta_data) VALUES
  ('00000000-0000-0000-0000-000000000001', 'owner@example.test', '{"display_name":"Owner"}'),
  ('00000000-0000-0000-0000-000000000002', 'assistant@example.test', '{"display_name":"Assistant"}'),
  ('00000000-0000-0000-0000-000000000003', 'moderator@example.test', '{"display_name":"Moderator"}'),
  ('00000000-0000-0000-0000-000000000004', 'member@example.test', '{"display_name":"Member"}'),
  ('00000000-0000-0000-0000-000000000005', 'outsider@example.test', '{"display_name":"Outsider"}');

-- A public approval-based challenge and a separate private challenge.
INSERT INTO public.challenges (
  id, title, owner_user_id, start_date, end_date, visibility, status,
  join_mode, max_members, member_count
) VALUES
  (
    '10000000-0000-0000-0000-000000000001',
    'Public approval test',
    '00000000-0000-0000-0000-000000000001',
    CURRENT_DATE - 1, CURRENT_DATE + 7,
    'public', 'active', 'approval', 20, 0
  ),
  (
    '10000000-0000-0000-0000-000000000002',
    'Private access test',
    '00000000-0000-0000-0000-000000000001',
    CURRENT_DATE - 1, CURRENT_DATE + 7,
    'private', 'active', 'invite', 20, 0
  );

INSERT INTO public.challenge_members (challenge_id, user_id, role, permissions) VALUES
  ('10000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000001', 'owner', ARRAY[]::text[]),
  ('10000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000002', 'assistant', ARRAY['manage_rules', 'manage_join_requests']::text[]),
  ('10000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000003', 'moderator', ARRAY['moderate_posts']::text[]),
  ('10000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000004', 'member', ARRAY[]::text[]),
  ('10000000-0000-0000-0000-000000000002', '00000000-0000-0000-0000-000000000001', 'owner', ARRAY[]::text[]),
  ('10000000-0000-0000-0000-000000000002', '00000000-0000-0000-0000-000000000004', 'member', ARRAY[]::text[]);

INSERT INTO public.habits (
  id, challenge_id, habit_key, name, description, sort_order, is_fasting,
  points, is_required, is_active, active_from, active_until
) VALUES (
  '30000000-0000-0000-0000-000000000001',
  '10000000-0000-0000-0000-000000000001',
  'reading', 'Read test goal', '', 1, false, 7, true, true,
  CURRENT_DATE - 1, NULL
);

-- Seed a post in the first challenge for moderator/comment-boundary checks.
INSERT INTO public.challenge_posts (id, challenge_id, author_id, content) VALUES
  (
    '20000000-0000-0000-0000-000000000001',
    '10000000-0000-0000-0000-000000000001',
    '00000000-0000-0000-0000-000000000001',
    'Seed owner post'
  ),
  (
    '20000000-0000-0000-0000-000000000002',
    '10000000-0000-0000-0000-000000000001',
    '00000000-0000-0000-0000-000000000004',
    'Seed member post for moderation'
  ),
  (
    '20000000-0000-0000-0000-000000000004',
    '10000000-0000-0000-0000-000000000002',
    '00000000-0000-0000-0000-000000000001',
    'Private challenge post'
  );

-- OWNER: full challenge authority; direct challenge writes remain column-limited.
BEGIN;
SET LOCAL ROLE authenticated;
SELECT pg_catalog.set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000001', true);

DO $owner$
DECLARE
  v_rows integer;
BEGIN
  IF NOT public.has_challenge_permission(
    '10000000-0000-0000-0000-000000000001', 'archive_challenge'
  ) THEN
    RAISE EXCEPTION 'Owner should retain full challenge authority';
  END IF;

  PERFORM public.set_challenge_member_access(
    '10000000-0000-0000-0000-000000000001',
    '00000000-0000-0000-0000-000000000002',
    'assistant',
    ARRAY['manage_rules', 'manage_join_requests']::text[]
  );

  INSERT INTO public.daily_logs (challenge_id, user_id, log_date)
  VALUES (
    '10000000-0000-0000-0000-000000000001',
    '00000000-0000-0000-0000-000000000001',
    CURRENT_DATE
  );

  INSERT INTO public.reading_logs (
    challenge_id, user_id, log_date, pages_read, book_title
  ) VALUES (
    '10000000-0000-0000-0000-000000000001',
    '00000000-0000-0000-0000-000000000001',
    CURRENT_DATE, 12, 'Owner private reading log'
  );

  UPDATE public.profiles
  SET display_name = 'Owner Updated'
  WHERE id = '00000000-0000-0000-0000-000000000001';
  GET DIAGNOSTICS v_rows = ROW_COUNT;
  IF v_rows <> 1 THEN
    RAISE EXCEPTION 'Owner could not update own display name';
  END IF;

  UPDATE public.profiles
  SET display_name = 'Attempted takeover'
  WHERE id = '00000000-0000-0000-0000-000000000002';
  GET DIAGNOSTICS v_rows = ROW_COUNT;
  IF v_rows <> 0 THEN
    RAISE EXCEPTION 'Profile RLS allowed updating another account';
  END IF;

  PERFORM public.test_expect_sqlstate(
    'UPDATE public.profiles SET avatar_url = ''https://example.invalid/avatar.png'' WHERE id = ''00000000-0000-0000-0000-000000000001''',
    ARRAY['42501']::text[]
  );

  PERFORM public.test_expect_sqlstate(
    'INSERT INTO public.profiles (id, display_name) VALUES (''00000000-0000-0000-0000-000000000005'', ''Forged'')',
    ARRAY['42501']::text[]
  );

  PERFORM public.test_expect_sqlstate(
    'DELETE FROM public.profiles WHERE id = ''00000000-0000-0000-0000-000000000001''',
    ARRAY['42501']::text[]
  );

  -- The challenge owner has only the two explicitly granted legacy settings
  -- columns, not direct authority over lifecycle, title or ownership fields.
  PERFORM public.test_expect_sqlstate(
    'UPDATE public.challenges SET status = ''completed'' WHERE id = ''10000000-0000-0000-0000-000000000001''',
    ARRAY['42501']::text[]
  );

  PERFORM public.test_expect_sqlstate(
    'UPDATE public.challenges SET title = ''Bypass RPC'' WHERE id = ''10000000-0000-0000-0000-000000000001''',
    ARRAY['42501']::text[]
  );

  UPDATE public.challenges
  SET reading_book = 'Allowed settings-only update'
  WHERE id = '10000000-0000-0000-0000-000000000001';
  GET DIAGNOSTICS v_rows = ROW_COUNT;
  IF v_rows <> 1 THEN
    RAISE EXCEPTION 'Owner could not update the explicitly granted reading_book column';
  END IF;
END;
$owner$;
COMMIT;

-- ASSISTANT: can perform the permissions delegated to it, but role labels
-- alone do not give owner, moderation, membership or lifecycle authority.
BEGIN;
SET LOCAL ROLE authenticated;
SELECT pg_catalog.set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000002', true);

DO $assistant$
BEGIN
  IF NOT public.has_challenge_permission(
    '10000000-0000-0000-0000-000000000001', 'manage_rules'
  ) THEN
    RAISE EXCEPTION 'Assistant should have delegated manage_rules';
  END IF;

  IF public.has_challenge_permission(
    '10000000-0000-0000-0000-000000000001', 'manage_members'
  ) THEN
    RAISE EXCEPTION 'Assistant received an undelegated manage_members permission';
  END IF;

  IF public.has_challenge_permission(
    '10000000-0000-0000-0000-000000000001', 'complete_challenge'
  ) THEN
    RAISE EXCEPTION 'Assistant received unapproved lifecycle authority';
  END IF;

  IF public.has_challenge_permission(
    '10000000-0000-0000-0000-000000000001', 'moderate_posts'
  ) THEN
    RAISE EXCEPTION 'Assistant inherited moderation authority from its role label';
  END IF;

  PERFORM public.create_challenge_goal(
    '10000000-0000-0000-0000-000000000001',
    'Assistant goal',
    'A goal added through the delegated manage_rules permission',
    4,
    true
  );

  PERFORM public.test_expect_sqlstate(
    'SELECT public.set_challenge_member_access(''10000000-0000-0000-0000-000000000001''::uuid, ''00000000-0000-0000-0000-000000000004''::uuid, ''assistant'', ARRAY[''manage_rules'']::text[])',
    ARRAY['P0001']::text[]
  );

  PERFORM public.test_expect_sqlstate(
    'SELECT public.set_challenge_status(''10000000-0000-0000-0000-000000000001''::uuid, ''completed'')',
    ARRAY['P0001']::text[]
  );

  PERFORM public.test_expect_sqlstate(
    'SELECT public.remove_challenge_member(''10000000-0000-0000-0000-000000000001''::uuid, ''00000000-0000-0000-0000-000000000004''::uuid)',
    ARRAY['P0001']::text[]
  );

  -- An assistant without moderate_posts cannot remove another author's post.
  DELETE FROM public.challenge_posts
  WHERE id = '20000000-0000-0000-0000-000000000002';
  IF NOT EXISTS (
    SELECT 1 FROM public.challenge_posts
    WHERE id = '20000000-0000-0000-0000-000000000002'
  ) THEN
    RAISE EXCEPTION 'Assistant deleted a post without moderate_posts';
  END IF;
END;
$assistant$;
COMMIT;

-- MODERATOR: receives only the explicit moderation permission, not owner powers.
BEGIN;
SET LOCAL ROLE authenticated;
SELECT pg_catalog.set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000003', true);

DO $moderator$
BEGIN
  IF NOT public.has_challenge_permission(
    '10000000-0000-0000-0000-000000000001', 'moderate_posts'
  ) THEN
    RAISE EXCEPTION 'Moderator should have delegated moderate_posts';
  END IF;

  IF public.has_challenge_permission(
    '10000000-0000-0000-0000-000000000001', 'manage_rules'
  ) OR public.has_challenge_permission(
    '10000000-0000-0000-0000-000000000001', 'manage_members'
  ) OR public.has_challenge_permission(
    '10000000-0000-0000-0000-000000000001', 'complete_challenge'
  ) THEN
    RAISE EXCEPTION 'Moderator inherited authority not granted by the owner';
  END IF;

  PERFORM public.test_expect_sqlstate(
    'SELECT public.create_challenge_goal(''10000000-0000-0000-0000-000000000001''::uuid, ''No permission'', '''', 2, true)',
    ARRAY['P0001']::text[]
  );

  PERFORM public.test_expect_sqlstate(
    'INSERT INTO public.challenge_posts (challenge_id, author_id, content, is_announcement) VALUES (''10000000-0000-0000-0000-000000000001''::uuid, ''00000000-0000-0000-0000-000000000003''::uuid, ''Unauthorized announcement'', true)',
    ARRAY['42501']::text[]
  );

  -- Moderation may remove a post by another participant.
  DELETE FROM public.challenge_posts
  WHERE id = '20000000-0000-0000-0000-000000000002';
END;
$moderator$;
COMMIT;

-- MEMBER: can submit ordinary work, but cannot alter rules, identities, points,
-- memberships, requests or official announcements.
BEGIN;
SET LOCAL ROLE authenticated;
SELECT pg_catalog.set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000004', true);

DO $member$
DECLARE
  v_points integer;
  v_rows integer;
BEGIN
  IF public.has_challenge_permission(
    '10000000-0000-0000-0000-000000000001', 'manage_rules'
  ) THEN
    RAISE EXCEPTION 'Ordinary member unexpectedly has manage_rules';
  END IF;

  PERFORM public.test_expect_sqlstate(
    'SELECT public.create_challenge_goal(''10000000-0000-0000-0000-000000000001''::uuid, ''Member goal'', '''', 2, true)',
    ARRAY['P0001']::text[]
  );

  PERFORM public.test_expect_sqlstate(
    'INSERT INTO public.challenge_members (challenge_id, user_id, role) VALUES (''10000000-0000-0000-0000-000000000001''::uuid, ''00000000-0000-0000-0000-000000000004''::uuid, ''owner'')',
    ARRAY['42501']::text[]
  );

  PERFORM public.test_expect_sqlstate(
    'INSERT INTO public.habits (challenge_id, habit_key, name, description, sort_order) VALUES (''10000000-0000-0000-0000-000000000001''::uuid, ''forged'', ''Forged goal'', '''', 99)',
    ARRAY['42501']::text[]
  );

  PERFORM public.test_expect_sqlstate(
    'INSERT INTO public.challenge_join_requests (challenge_id, user_id, status, reviewed_by, reviewed_at) VALUES (''10000000-0000-0000-0000-000000000001''::uuid, ''00000000-0000-0000-0000-000000000004''::uuid, ''approved'', ''00000000-0000-0000-0000-000000000004''::uuid, pg_catalog.now())',
    ARRAY['42501']::text[]
  );

  -- Direct progress writes cannot claim another account's identity.
  PERFORM public.test_expect_sqlstate(
    'INSERT INTO public.daily_logs (challenge_id, user_id, log_date) VALUES (''10000000-0000-0000-0000-000000000001''::uuid, ''00000000-0000-0000-0000-000000000001''::uuid, CURRENT_DATE)',
    ARRAY['42501', 'P0001']::text[]
  );

  PERFORM public.test_expect_sqlstate(
    'INSERT INTO public.habit_completions (challenge_id, user_id, habit_id, log_date, points_awarded) VALUES (''10000000-0000-0000-0000-000000000001''::uuid, ''00000000-0000-0000-0000-000000000001''::uuid, ''30000000-0000-0000-0000-000000000001''::uuid, CURRENT_DATE, 999)',
    ARRAY['42501', 'P0001']::text[]
  );

  -- Even if the caller supplies a forged points_awarded value on INSERT,
  -- the BEFORE trigger replaces it with the configured goal points.
  INSERT INTO public.habit_completions (
    challenge_id, user_id, habit_id, log_date, quantity, points_awarded
  ) VALUES (
    '10000000-0000-0000-0000-000000000001',
    '00000000-0000-0000-0000-000000000004',
    '30000000-0000-0000-0000-000000000001',
    CURRENT_DATE, 1, 999
  )
  RETURNING points_awarded INTO v_points;

  IF v_points <> 7 THEN
    RAISE EXCEPTION 'Forged points_awarded was not overwritten by the configured goal points';
  END IF;

  PERFORM public.test_expect_sqlstate(
    'UPDATE public.habit_completions SET points_awarded = 999 WHERE challenge_id = ''10000000-0000-0000-0000-000000000001''::uuid AND user_id = ''00000000-0000-0000-0000-000000000004''::uuid AND habit_id = ''30000000-0000-0000-0000-000000000001''::uuid AND log_date = CURRENT_DATE',
    ARRAY['42501']::text[]
  );

  PERFORM public.test_expect_sqlstate(
    'INSERT INTO public.habit_completions (challenge_id, user_id, habit_id, log_date, points_awarded) VALUES (''10000000-0000-0000-0000-000000000001''::uuid, ''00000000-0000-0000-0000-000000000004''::uuid, ''30000000-0000-0000-0000-000000000001''::uuid, CURRENT_DATE, 500)',
    ARRAY['23505']::text[]
  );

  PERFORM public.test_expect_sqlstate(
    'INSERT INTO public.user_xp_ledger (user_id, source_type, source_key, xp_amount, status) VALUES (''00000000-0000-0000-0000-000000000004''::uuid, ''achievement'', ''self-awarded'', 9999, ''awarded'')',
    ARRAY['42501']::text[]
  );

  SELECT COUNT(*) INTO v_rows
  FROM public.habit_completions
  WHERE challenge_id = '10000000-0000-0000-0000-000000000001'
    AND user_id = '00000000-0000-0000-0000-000000000004';
  IF v_rows <> 1 THEN
    RAISE EXCEPTION 'Repeated completion request created duplicate points rows';
  END IF;

  SELECT COUNT(*) INTO v_rows
  FROM public.challenge_members
  WHERE challenge_id = '10000000-0000-0000-0000-000000000001';
  IF v_rows <> 1 THEN
    RAISE EXCEPTION 'Member read peer membership rows directly instead of only their own row';
  END IF;

  SELECT COUNT(*) INTO v_rows
  FROM public.daily_logs
  WHERE challenge_id = '10000000-0000-0000-0000-000000000001'
    AND user_id = '00000000-0000-0000-0000-000000000001';
  IF v_rows <> 0 THEN
    RAISE EXCEPTION 'Member can read another participant''s daily logs';
  END IF;

  SELECT COUNT(*) INTO v_rows
  FROM public.reading_logs
  WHERE challenge_id = '10000000-0000-0000-0000-000000000001'
    AND user_id = '00000000-0000-0000-0000-000000000001';
  IF v_rows <> 0 THEN
    RAISE EXCEPTION 'Member can read another participant''s personal reading logs';
  END IF;

  SELECT COUNT(*) INTO v_rows
  FROM public.habit_completions
  WHERE user_id = '00000000-0000-0000-0000-000000000001';
  IF v_rows <> 0 THEN
    RAISE EXCEPTION 'Member can read another participant''s raw completion rows';
  END IF;

  -- A member may create a regular post, but cannot mark it as official.
  INSERT INTO public.challenge_posts (id, challenge_id, author_id, content)
  VALUES (
    '20000000-0000-0000-0000-000000000003',
    '10000000-0000-0000-0000-000000000001',
    '00000000-0000-0000-0000-000000000004',
    'Regular member post'
  );

  PERFORM public.test_expect_sqlstate(
    'INSERT INTO public.challenge_posts (challenge_id, author_id, content, is_announcement) VALUES (''10000000-0000-0000-0000-000000000001''::uuid, ''00000000-0000-0000-0000-000000000004''::uuid, ''Forged announcement'', true)',
    ARRAY['42501']::text[]
  );

  -- Cross-challenge comment references must be rejected even if the author is
  -- a member of both challenges.
  PERFORM public.test_expect_sqlstate(
    'INSERT INTO public.challenge_comments (post_id, challenge_id, author_id, content) VALUES (''20000000-0000-0000-0000-000000000001''::uuid, ''10000000-0000-0000-0000-000000000002''::uuid, ''00000000-0000-0000-0000-000000000004''::uuid, ''Cross-challenge comment'')',
    ARRAY['42501', '23503', '23514']::text[]
  );

  INSERT INTO public.challenge_comments (post_id, challenge_id, author_id, content)
  VALUES (
    '20000000-0000-0000-0000-000000000003',
    '10000000-0000-0000-0000-000000000001',
    '00000000-0000-0000-0000-000000000004',
    'Valid comment'
  );
END;
$member$;
COMMIT;

-- NON-MEMBER: cannot read a private challenge or invoke member-only RPCs.
-- It can submit a join request to the public approval challenge via RPC only.
BEGIN;
SET LOCAL ROLE authenticated;
SELECT pg_catalog.set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000005', true);

DO $outsider$
DECLARE
  v_rows integer;
BEGIN
  SELECT COUNT(*) INTO v_rows
  FROM public.challenges
  WHERE id = '10000000-0000-0000-0000-000000000002';
  IF v_rows <> 0 THEN
    RAISE EXCEPTION 'Non-member read a private challenge row';
  END IF;

  SELECT COUNT(*) INTO v_rows
  FROM public.challenge_posts
  WHERE challenge_id = '10000000-0000-0000-0000-000000000002';
  IF v_rows <> 0 THEN
    RAISE EXCEPTION 'Non-member read private challenge posts';
  END IF;

  SELECT COUNT(*) INTO v_rows
  FROM public.profiles
  WHERE id = '00000000-0000-0000-0000-000000000001';
  IF v_rows <> 0 THEN
    RAISE EXCEPTION 'Non-member read a profile outside shared challenges';
  END IF;

  PERFORM public.test_expect_sqlstate(
    'SELECT * FROM public.get_challenge_members(''10000000-0000-0000-0000-000000000002''::uuid)',
    ARRAY['P0001']::text[]
  );

  PERFORM public.test_expect_sqlstate(
    'SELECT * FROM public.get_challenge_leaderboard(''10000000-0000-0000-0000-000000000002''::uuid)',
    ARRAY['P0001']::text[]
  );

  PERFORM public.test_expect_sqlstate(
    'SELECT public.request_join_challenge(''10000000-0000-0000-0000-000000000002''::uuid, ''Private invite bypass attempt'')',
    ARRAY['P0001']::text[]
  );

  PERFORM public.test_expect_sqlstate(
    'SELECT public.join_public_challenge(''10000000-0000-0000-0000-000000000002''::uuid)',
    ARRAY['P0001']::text[]
  );

  PERFORM public.test_expect_sqlstate(
    'INSERT INTO public.challenge_members (challenge_id, user_id, role) VALUES (''10000000-0000-0000-0000-000000000002''::uuid, ''00000000-0000-0000-0000-000000000005''::uuid, ''member'')',
    ARRAY['42501']::text[]
  );

  PERFORM public.test_expect_sqlstate(
    'INSERT INTO public.challenge_join_requests (challenge_id, user_id, status) VALUES (''10000000-0000-0000-0000-000000000001''::uuid, ''00000000-0000-0000-0000-000000000005''::uuid, ''approved'')',
    ARRAY['42501']::text[]
  );
END;
$outsider$;

SELECT public.request_join_challenge(
  '10000000-0000-0000-0000-000000000001'::uuid,
  'Integration test join request'
) AS outsider_request_id
\gset
COMMIT;

-- ASSISTANT: the delegated request manager may read and review the pending
-- request, but an ordinary member may not.
BEGIN;
SET LOCAL ROLE authenticated;
SELECT pg_catalog.set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000002', true);

DO $request_manager$
DECLARE
  v_rows integer;
BEGIN
  SELECT COUNT(*) INTO v_rows
  FROM public.get_challenge_join_requests(
    '10000000-0000-0000-0000-000000000001'::uuid
  );
  IF v_rows <> 1 THEN
    RAISE EXCEPTION 'Delegated join-request manager did not see the pending request';
  END IF;
END;
$request_manager$;

SELECT public.review_challenge_join_request(:'outsider_request_id'::uuid, true);
SELECT public.test_expect_sqlstate(
  pg_catalog.format(
    'SELECT public.review_challenge_join_request(%L::uuid, true)',
    :'outsider_request_id'
  ),
  ARRAY['P0001']::text[]
);
COMMIT;

-- MEMBER cannot review requests even after the requester is now a challenge
-- member. The review permission is independent of ordinary membership.
BEGIN;
SET LOCAL ROLE authenticated;
SELECT pg_catalog.set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000004', true);
SELECT public.test_expect_sqlstate(
  pg_catalog.format(
    'SELECT public.review_challenge_join_request(%L::uuid, false)',
    :'outsider_request_id'
  ),
  ARRAY['P0001']::text[]
);
COMMIT;

-- The database trigger records one pending candidate per member on completion.
-- It deliberately assigns no numeric XP until the product policy is approved.
UPDATE public.challenges
SET status = 'completed'
WHERE id = '10000000-0000-0000-0000-000000000001';

UPDATE public.challenges
SET status = 'completed'
WHERE id = '10000000-0000-0000-0000-000000000001';

DO $xp_events$
DECLARE
  v_rows integer;
  v_invalid integer;
BEGIN
  SELECT COUNT(*) INTO v_rows
  FROM public.user_xp_ledger
  WHERE source_type = 'challenge_completion'
    AND source_key = '10000000-0000-0000-0000-000000000001';

  IF v_rows <> 5 THEN
    RAISE EXCEPTION 'Expected one completion candidate for each of the five challenge members; got %', v_rows;
  END IF;

  SELECT COUNT(*) INTO v_invalid
  FROM public.user_xp_ledger
  WHERE source_type = 'challenge_completion'
    AND source_key = '10000000-0000-0000-0000-000000000001'
    AND (status <> 'pending_policy' OR xp_amount IS NOT NULL OR awarded_at IS NOT NULL);

  IF v_invalid <> 0 THEN
    RAISE EXCEPTION 'A completion candidate was awarded XP without approved policy values';
  END IF;
END;
$xp_events$;

-- The signed-in member sees only their own XP ledger, and daily competition
-- points do not become general XP.
BEGIN;
SET LOCAL ROLE authenticated;
SELECT pg_catalog.set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000004', true);

DO $xp_self$
DECLARE
  v_xp integer;
  v_rows integer;
BEGIN
  SELECT progress.xp INTO v_xp
  FROM public.get_my_progress() AS progress;

  IF v_xp <> 0 THEN
    RAISE EXCEPTION 'Pending XP candidates or competition points leaked into general XP';
  END IF;

  SELECT COUNT(*) INTO v_rows
  FROM public.user_xp_ledger
  WHERE user_id = '00000000-0000-0000-0000-000000000001';

  IF v_rows <> 0 THEN
    RAISE EXCEPTION 'A user read another account''s XP ledger rows';
  END IF;

  PERFORM public.test_expect_sqlstate(
    'UPDATE public.user_xp_ledger SET xp_amount = 9999 WHERE user_id = ''00000000-0000-0000-0000-000000000004''',
    ARRAY['42501']::text[]
  );
END;
$xp_self$;
COMMIT;

-- D-081: follows are directional; friendship is mutual and requires acceptance.
BEGIN;
SET LOCAL ROLE authenticated;
SELECT pg_catalog.set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000001', true);
SELECT public.follow_user('00000000-0000-0000-0000-000000000004'::uuid);
SELECT public.follow_user('00000000-0000-0000-0000-000000000004'::uuid);
SELECT public.test_expect_sqlstate(
 'SELECT public.follow_user(''00000000-0000-0000-0000-000000000001''::uuid)',
 ARRAY['P0001']::text[]
);
SELECT public.test_expect_sqlstate(
 'INSERT INTO public.user_follows (follower_id, followed_id) VALUES (''00000000-0000-0000-0000-000000000001''::uuid, ''00000000-0000-0000-0000-000000000005''::uuid)',
 ARRAY['42501']::text[]
);
SELECT public.send_friend_request('00000000-0000-0000-0000-000000000004'::uuid) AS social_request_id
\gset
SELECT public.test_expect_sqlstate(
 'SELECT public.send_friend_request(''00000000-0000-0000-0000-000000000004''::uuid)',
 ARRAY['P0001']::text[]
);
COMMIT;

-- Unrelated users cannot inspect or process another pair's request.
BEGIN;
SET LOCAL ROLE authenticated;
SELECT pg_catalog.set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000005', true);
SELECT public.test_expect_sqlstate(
 pg_catalog.format('SELECT public.respond_friend_request(%L::uuid, true)', :'social_request_id'),
 ARRAY['P0001']::text[]
);
DO $social_request_isolation$
DECLARE v_rows integer;
BEGIN
 SELECT COUNT(*) INTO v_rows FROM public.user_friend_requests
 WHERE requester_id='00000000-0000-0000-0000-000000000001'
   AND recipient_id='00000000-0000-0000-0000-000000000004';
 IF v_rows <> 0 THEN RAISE EXCEPTION 'Unrelated account read another pair''s friend request'; END IF;
END;
$social_request_isolation$;
COMMIT;

-- Only the request recipient can accept; the stored friendship is canonical.
BEGIN;
SET LOCAL ROLE authenticated;
SELECT pg_catalog.set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000004', true);
SELECT public.respond_friend_request(:'social_request_id'::uuid, true);
DO $social_acceptance$
DECLARE v_relationship record; v_rows integer;
BEGIN
 SELECT * INTO v_relationship FROM public.get_social_relationship('00000000-0000-0000-0000-000000000001'::uuid);
 IF NOT v_relationship.are_friends OR NOT v_relationship.is_followed_by THEN
   RAISE EXCEPTION 'Accepted friendship or independent follow state was not recorded';
 END IF;
 SELECT COUNT(*) INTO v_rows FROM public.user_friendships
 WHERE user_low_id='00000000-0000-0000-0000-000000000001'
   AND user_high_id='00000000-0000-0000-0000-000000000004';
 IF v_rows <> 1 THEN RAISE EXCEPTION 'Friendship was not stored once'; END IF;
END;
$social_acceptance$;
SELECT public.test_expect_sqlstate(
 'SELECT public.send_friend_request(''00000000-0000-0000-0000-000000000001''::uuid)',
 ARRAY['P0001']::text[]
);
COMMIT;

-- Owner-controlled visibility. Friends-only is an accepted mutual friendship.
BEGIN;
SET LOCAL ROLE authenticated;
SELECT pg_catalog.set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000001', true);
UPDATE public.profiles SET profile_visibility='friends'
WHERE id='00000000-0000-0000-0000-000000000001';
SELECT public.test_expect_sqlstate(
 'UPDATE public.profiles SET profile_visibility = ''invalid'' WHERE id = ''00000000-0000-0000-0000-000000000001''',
 ARRAY['23514']::text[]
);
DO $profile_visibility_owner_only$
DECLARE v_rows integer;
BEGIN
 UPDATE public.profiles SET profile_visibility='public'
 WHERE id='00000000-0000-0000-0000-000000000004';
 GET DIAGNOSTICS v_rows=ROW_COUNT;
 IF v_rows <> 0 THEN RAISE EXCEPTION 'A user changed another account''s profile visibility'; END IF;
END;
$profile_visibility_owner_only$;
COMMIT;

-- Direct profile-row reads honor D-062. Challenge-scoped identity is a
-- separate, limited projection intentionally available to current members under D-082.
BEGIN;
SET LOCAL ROLE authenticated;
SELECT pg_catalog.set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000004', true);
DO $friend_profile_row_access$
DECLARE v_rows integer;
BEGIN
 SELECT COUNT(*) INTO v_rows FROM public.profiles
 WHERE id='00000000-0000-0000-0000-000000000001';
 IF v_rows <> 1 THEN RAISE EXCEPTION 'Accepted friend could not read a friends-only profile row'; END IF;
END;
$friend_profile_row_access$;
COMMIT;

BEGIN;
SET LOCAL ROLE authenticated;
SELECT pg_catalog.set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000005', true);
SELECT public.follow_user('00000000-0000-0000-0000-000000000001'::uuid);
DO $follower_profile_row_denied$
DECLARE v_rows integer;
BEGIN
 SELECT COUNT(*) INTO v_rows FROM public.profiles
 WHERE id='00000000-0000-0000-0000-000000000001';
 IF v_rows <> 0 THEN RAISE EXCEPTION 'One-way follower read a friends-only profile row'; END IF;
END;
$follower_profile_row_denied$;
COMMIT;



SELECT pg_catalog.set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000004', false);
DO $friend_can_view$
BEGIN
 IF NOT public.can_view_profile('00000000-0000-0000-0000-000000000001'::uuid) THEN
   RAISE EXCEPTION 'Accepted friend could not view friends-only profile';
 END IF;
END;
$friend_can_view$;
SELECT pg_catalog.set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000005', false);
DO $non_friend_cannot_view$
BEGIN
 IF public.can_view_profile('00000000-0000-0000-0000-000000000001'::uuid) THEN
   RAISE EXCEPTION 'Non-friend could view friends-only profile';
 END IF;
END;
$non_friend_cannot_view$;
SELECT pg_catalog.set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000001', false);
DO $owner_can_view$
BEGIN
 IF NOT public.can_view_profile('00000000-0000-0000-0000-000000000001'::uuid) THEN
   RAISE EXCEPTION 'Owner could not view own private profile';
 END IF;
END;
$owner_can_view$;

-- Removing friendship does not remove a separate follow relationship.
BEGIN;
SET LOCAL ROLE authenticated;
SELECT pg_catalog.set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000004', true);
SELECT public.remove_friend('00000000-0000-0000-0000-000000000001'::uuid);
DO $after_unfriend$
DECLARE v_relationship record;
BEGIN
 SELECT * INTO v_relationship FROM public.get_social_relationship('00000000-0000-0000-0000-000000000001'::uuid);
 IF v_relationship.are_friends OR NOT v_relationship.is_followed_by THEN
   RAISE EXCEPTION 'Unfriending changed the independent follow relationship';
 END IF;
END;
$after_unfriend$;
DO $profile_row_hidden_after_unfriend$
DECLARE v_rows integer;
BEGIN
 SELECT COUNT(*) INTO v_rows FROM public.profiles
 WHERE id='00000000-0000-0000-0000-000000000001';
 IF v_rows <> 0 THEN RAISE EXCEPTION 'Removed friend retained direct profile-row access'; END IF;
END;
$profile_row_hidden_after_unfriend$;

COMMIT;
SELECT pg_catalog.set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000004', false);
DO $removed_friend_cannot_view$
BEGIN
 IF public.can_view_profile('00000000-0000-0000-0000-000000000001'::uuid) THEN
   RAISE EXCEPTION 'Removed friend retained friends-only profile access';
 END IF;
END;
$removed_friend_cannot_view$;

BEGIN;
SET LOCAL ROLE authenticated;
SELECT pg_catalog.set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000001', true);
SELECT public.unfollow_user('00000000-0000-0000-0000-000000000004'::uuid);
UPDATE public.profiles SET profile_visibility='public'
WHERE id='00000000-0000-0000-0000-000000000001';
COMMIT;
SELECT pg_catalog.set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000005', false);
DO $public_profile_access$
BEGIN
 IF NOT public.can_view_profile('00000000-0000-0000-0000-000000000001'::uuid) THEN
   RAISE EXCEPTION 'Public profile was not visible to an unrelated signed-in user';
 END IF;
END;
$public_profile_access$; 
BEGIN;
SET LOCAL ROLE authenticated;
SELECT pg_catalog.set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000005', true);
DO $public_profile_row_access$
DECLARE v_rows integer;
BEGIN
 SELECT COUNT(*) INTO v_rows FROM public.profiles
 WHERE id='00000000-0000-0000-0000-000000000001';
 IF v_rows <> 1 THEN RAISE EXCEPTION 'Public profile row was not visible'; END IF;
END;
$public_profile_row_access$;
COMMIT;


-- Request owners can cancel; recipients can decline; third parties cannot cancel.
BEGIN;
SET LOCAL ROLE authenticated;
SELECT pg_catalog.set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000002', true);
SELECT public.send_friend_request('00000000-0000-0000-0000-000000000005'::uuid) AS cancel_request_id
\gset
SELECT public.cancel_friend_request(:'cancel_request_id'::uuid);
DO $cancelled_request_state$
DECLARE v_rows integer;
BEGIN
 SELECT COUNT(*) INTO v_rows
 FROM public.user_friend_requests
 WHERE requester_id='00000000-0000-0000-0000-000000000002'
   AND recipient_id='00000000-0000-0000-0000-000000000005'
   AND status='canceled' AND responded_at IS NOT NULL;
 IF v_rows <> 1 THEN RAISE EXCEPTION 'Requester cancellation was not persisted'; END IF;
END;
$cancelled_request_state$;
COMMIT;

BEGIN;
SET LOCAL ROLE authenticated;
SELECT pg_catalog.set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000002', true);
SELECT public.send_friend_request('00000000-0000-0000-0000-000000000005'::uuid) AS decline_request_id
\gset
COMMIT;

BEGIN;
SET LOCAL ROLE authenticated;
SELECT pg_catalog.set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000001', true);
SELECT public.test_expect_sqlstate(
 pg_catalog.format('SELECT public.cancel_friend_request(%L::uuid)', :'decline_request_id'),
 ARRAY['P0001']::text[]
);
COMMIT;

BEGIN;
SET LOCAL ROLE authenticated;
SELECT pg_catalog.set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000005', true);
SELECT public.respond_friend_request(:'decline_request_id'::uuid, false);
DO $declined_request_state$
DECLARE v_rows integer;
BEGIN
 SELECT COUNT(*) INTO v_rows
 FROM public.user_friend_requests
 WHERE requester_id='00000000-0000-0000-0000-000000000002'
   AND recipient_id='00000000-0000-0000-0000-000000000005'
   AND status='declined' AND responded_at IS NOT NULL;
 IF v_rows <> 1 THEN RAISE EXCEPTION 'Recipient rejection was not persisted'; END IF;
 SELECT COUNT(*) INTO v_rows
 FROM public.user_friendships
 WHERE user_low_id='00000000-0000-0000-0000-000000000002'
   AND user_high_id='00000000-0000-0000-0000-000000000005';
 IF v_rows <> 0 THEN RAISE EXCEPTION 'Declining a request created a friendship'; END IF;
END;
$declined_request_state$;
COMMIT;

-- D-082: regular challenge members see basic peer identity and points,
-- but not private profile rows, peer analytics or administrative metadata.
-- Make every challenge participant's profile explicitly private for this check.
UPDATE public.profiles
SET profile_visibility = 'private'
WHERE id IN (
  '00000000-0000-0000-0000-000000000001',
  '00000000-0000-0000-0000-000000000002',
  '00000000-0000-0000-0000-000000000003',
  '00000000-0000-0000-0000-000000000004'
);

BEGIN;
SET LOCAL ROLE authenticated;
SELECT pg_catalog.set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000004', true);
DO $member_competition_scope$
DECLARE
  v_role text;
  v_permissions text[];
  v_identity_name text;
  v_profile_rows integer;
  v_points integer;
  v_possible integer;
  v_adherence numeric;
  v_full_days integer;
  v_habits_done integer;
  v_pages integer;
  v_streak integer;
BEGIN
  -- The same private profile is not readable from the raw profiles table.
  SELECT COUNT(*) INTO v_profile_rows
  FROM public.profiles
  WHERE id = '00000000-0000-0000-0000-000000000001';
  IF v_profile_rows <> 0 THEN
    RAISE EXCEPTION 'A challenge member read another participant private profile row';
  END IF;

  -- But the challenge-scoped RPC returns the approved identity projection.
  SELECT display_name INTO v_identity_name
  FROM public.get_challenge_members('10000000-0000-0000-0000-000000000001'::uuid)
  WHERE user_id = '00000000-0000-0000-0000-000000000001';
  IF v_identity_name IS NULL OR v_identity_name = '' THEN
    RAISE EXCEPTION 'D-082 challenge identity was hidden by D-062 profile privacy';
  END IF;

  SELECT role, permissions INTO v_role, v_permissions
  FROM public.get_challenge_members('10000000-0000-0000-0000-000000000001'::uuid)
  WHERE user_id = '00000000-0000-0000-0000-000000000001';

  IF v_role IS NOT NULL OR v_permissions IS NOT NULL THEN
    RAISE EXCEPTION 'Ordinary member received another participant role or permissions';
  END IF;

  SELECT points, possible_points, adherence_pct, full_days, habits_done, pages_read, best_streak
  INTO v_points, v_possible, v_adherence, v_full_days, v_habits_done, v_pages, v_streak
  FROM public.get_challenge_leaderboard('10000000-0000-0000-0000-000000000001'::uuid)
  WHERE user_id = '00000000-0000-0000-0000-000000000001';

  IF v_points IS NULL THEN
    RAISE EXCEPTION 'Ordinary member could not see a peer competition score';
  END IF;
  IF v_possible IS NOT NULL OR v_adherence IS NOT NULL OR v_full_days IS NOT NULL
    OR v_habits_done IS NOT NULL OR v_pages IS NOT NULL OR v_streak IS NOT NULL THEN
    RAISE EXCEPTION 'Ordinary member received detailed peer analytics';
  END IF;

  SELECT possible_points, adherence_pct, full_days, habits_done, pages_read, best_streak
  INTO v_possible, v_adherence, v_full_days, v_habits_done, v_pages, v_streak
  FROM public.get_challenge_leaderboard('10000000-0000-0000-0000-000000000001'::uuid)
  WHERE user_id = '00000000-0000-0000-0000-000000000004';

  IF v_possible IS NULL OR v_adherence IS NULL OR v_full_days IS NULL
    OR v_habits_done IS NULL OR v_pages IS NULL OR v_streak IS NULL THEN
    RAISE EXCEPTION 'Participant could not see their own detailed competition metrics';
  END IF;
  IF v_habits_done <> 1 THEN
    RAISE EXCEPTION 'Leaderboard habits_done must count completion rows, not awarded points';
  END IF;
END;
$member_competition_scope$;
COMMIT;

-- The owner has implicit member-management and analytics permissions.
BEGIN;
SET LOCAL ROLE authenticated;
SELECT pg_catalog.set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000001', true);
DO $owner_competition_scope$
DECLARE
  v_role text;
  v_permissions text[];
  v_possible integer;
  v_adherence numeric;
BEGIN
  SELECT role, permissions INTO v_role, v_permissions
  FROM public.get_challenge_members('10000000-0000-0000-0000-000000000001'::uuid)
  WHERE user_id = '00000000-0000-0000-0000-000000000002';

  IF v_role <> 'assistant' OR NOT ('manage_rules' = ANY(v_permissions)) THEN
    RAISE EXCEPTION 'Challenge owner could not inspect delegated role and permissions';
  END IF;

  SELECT possible_points, adherence_pct INTO v_possible, v_adherence
  FROM public.get_challenge_leaderboard('10000000-0000-0000-0000-000000000001'::uuid)
  WHERE user_id = '00000000-0000-0000-0000-000000000004';

  IF v_possible IS NULL OR v_adherence IS NULL THEN
    RAISE EXCEPTION 'Challenge owner could not inspect participant analytics';
  END IF;
END;
$owner_competition_scope$;
COMMIT;

-- Member-management and analytics are independent delegated permissions.
BEGIN;
SET LOCAL ROLE authenticated;
SELECT pg_catalog.set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000001', true);
SELECT public.set_challenge_member_access(
  '10000000-0000-0000-0000-000000000001'::uuid,
  '00000000-0000-0000-0000-000000000002'::uuid,
  'assistant',
  ARRAY['manage_rules', 'manage_join_requests', 'manage_members']::text[]
);
COMMIT;

BEGIN;
SET LOCAL ROLE authenticated;
SELECT pg_catalog.set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000002', true);
DO $delegated_member_management_scope$
DECLARE
  v_role text;
  v_permissions text[];
  v_possible integer;
BEGIN
  SELECT role, permissions INTO v_role, v_permissions
  FROM public.get_challenge_members('10000000-0000-0000-0000-000000000001'::uuid)
  WHERE user_id = '00000000-0000-0000-0000-000000000003';

  IF v_role <> 'moderator' OR NOT ('moderate_posts' = ANY(v_permissions)) THEN
    RAISE EXCEPTION 'Delegated member manager could not inspect member roles and permissions';
  END IF;

  SELECT possible_points INTO v_possible
  FROM public.get_challenge_leaderboard('10000000-0000-0000-0000-000000000001'::uuid)
  WHERE user_id = '00000000-0000-0000-0000-000000000004';

  IF v_possible IS NOT NULL THEN
    RAISE EXCEPTION 'Member-management permission incorrectly granted analytics access';
  END IF;
END;
$delegated_member_management_scope$;
COMMIT;

BEGIN;
SET LOCAL ROLE authenticated;
SELECT pg_catalog.set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000001', true);
SELECT public.set_challenge_member_access(
  '10000000-0000-0000-0000-000000000001'::uuid,
  '00000000-0000-0000-0000-000000000002'::uuid,
  'assistant',
  ARRAY['manage_rules', 'manage_join_requests', 'manage_members', 'view_analytics']::text[]
);
COMMIT;

BEGIN;
SET LOCAL ROLE authenticated;
SELECT pg_catalog.set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000002', true);
DO $delegated_analytics_scope$
DECLARE
  v_possible integer;
  v_adherence numeric;
  v_pages integer;
BEGIN
  SELECT possible_points, adherence_pct, pages_read
  INTO v_possible, v_adherence, v_pages
  FROM public.get_challenge_leaderboard('10000000-0000-0000-0000-000000000001'::uuid)
  WHERE user_id = '00000000-0000-0000-0000-000000000004';

  IF v_possible IS NULL OR v_adherence IS NULL OR v_pages IS NULL THEN
    RAISE EXCEPTION 'Delegated analytics manager could not inspect peer analytics';
  END IF;
END;
$delegated_analytics_scope$;
COMMIT;

-- D-062: profile visibility applies to anon/public, accepted friends and private owners.
-- Public-profile RPC returns only the target's own profile information and
-- excludes history/awards from private challenges for other viewers.
DELETE FROM public.user_friendships
WHERE user_low_id = '00000000-0000-0000-0000-000000000001'
  AND user_high_id IN ('00000000-0000-0000-0000-000000000004'::uuid,
                       '00000000-0000-0000-0000-000000000005'::uuid);
DELETE FROM public.user_friend_requests
WHERE (requester_id = '00000000-0000-0000-0000-000000000001'
       AND recipient_id IN ('00000000-0000-0000-0000-000000000004'::uuid,
                            '00000000-0000-0000-0000-000000000005'::uuid))
   OR (recipient_id = '00000000-0000-0000-0000-000000000001'
       AND requester_id IN ('00000000-0000-0000-0000-000000000004'::uuid,
                            '00000000-0000-0000-0000-000000000005'::uuid));
DELETE FROM public.user_follows
WHERE follower_id IN ('00000000-0000-0000-0000-000000000004'::uuid,
                     '00000000-0000-0000-0000-000000000005'::uuid)
  AND followed_id = '00000000-0000-0000-0000-000000000001';

BEGIN;
SET LOCAL ROLE authenticated;
SELECT pg_catalog.set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000001', true);
UPDATE public.profiles SET profile_visibility = 'public'
WHERE id = '00000000-0000-0000-0000-000000000001';
COMMIT;

BEGIN;
SET LOCAL ROLE anon;
SELECT pg_catalog.set_config('request.jwt.claim.sub', '', true);
DO $public_profile_visibility$
DECLARE
  v_count integer;
  v_history jsonb;
  v_xp integer;
BEGIN
  SELECT count(*) INTO v_count
  FROM public.get_visible_profile('00000000-0000-0000-0000-000000000001'::uuid);

  SELECT challenge_history, xp INTO v_history, v_xp
  FROM public.get_visible_profile('00000000-0000-0000-0000-000000000001'::uuid);

  IF v_count <> 1 THEN
    RAISE EXCEPTION 'Anonymous viewer could not read a public profile through its RPC';
  END IF;
  IF v_history IS NULL OR jsonb_array_length(v_history) <> 1 THEN
    RAISE EXCEPTION 'Public profile history exposed a private challenge or omitted the public challenge';
  END IF;
  IF v_history::text LIKE '%10000000-0000-0000-0000-000000000002%' THEN
    RAISE EXCEPTION 'Public profile exposed participation in a private challenge';
  END IF;
  IF v_xp IS NULL THEN
    RAISE EXCEPTION 'Public profile omitted the XP total';
  END IF;
END;
$public_profile_visibility$;
COMMIT;

BEGIN;
SET LOCAL ROLE authenticated;
SELECT pg_catalog.set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000001', true);
UPDATE public.profiles SET profile_visibility = 'friends'
WHERE id = '00000000-0000-0000-0000-000000000001';
SELECT public.send_friend_request('00000000-0000-0000-0000-000000000004'::uuid);
COMMIT;

BEGIN;
SET LOCAL ROLE authenticated;
SELECT pg_catalog.set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000004', true);
DO $accept_profile_friend$
DECLARE
  v_request_id uuid;
BEGIN
  SELECT id INTO v_request_id
  FROM public.user_friend_requests
  WHERE requester_id = '00000000-0000-0000-0000-000000000001'
    AND recipient_id = '00000000-0000-0000-0000-000000000004'
    AND status = 'pending';
  IF v_request_id IS NULL THEN
    RAISE EXCEPTION 'Profile privacy fixture friend request was not created';
  END IF;
  PERFORM public.respond_friend_request(v_request_id, true);
END;
$accept_profile_friend$;
COMMIT;

BEGIN;
SET LOCAL ROLE authenticated;
SELECT pg_catalog.set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000005', true);
SELECT public.follow_user('00000000-0000-0000-0000-000000000001'::uuid);
COMMIT;

BEGIN;
SET LOCAL ROLE authenticated;
SELECT pg_catalog.set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000004', true);
DO $accepted_friend_profile$
DECLARE v_count integer;
BEGIN
  SELECT count(*) INTO v_count
  FROM public.get_visible_profile('00000000-0000-0000-0000-000000000001'::uuid);
  IF v_count <> 1 THEN
    RAISE EXCEPTION 'Accepted friend could not read a friends-only profile';
  END IF;
END;
$accepted_friend_profile$;
COMMIT;

BEGIN;
SET LOCAL ROLE authenticated;
SELECT pg_catalog.set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000005', true);
DO $follower_not_friend_profile$
DECLARE v_count integer;
BEGIN
  SELECT count(*) INTO v_count
  FROM public.get_visible_profile('00000000-0000-0000-0000-000000000001'::uuid);
  IF v_count <> 0 THEN
    RAISE EXCEPTION 'One-way follower could read a friends-only profile';
  END IF;
END;
$follower_not_friend_profile$;
COMMIT;

BEGIN;
SET LOCAL ROLE authenticated;
SELECT pg_catalog.set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000001', true);
SELECT public.remove_friend('00000000-0000-0000-0000-000000000004'::uuid);
UPDATE public.profiles SET profile_visibility = 'private'
WHERE id = '00000000-0000-0000-0000-000000000001';
COMMIT;

BEGIN;
SET LOCAL ROLE authenticated;
SELECT pg_catalog.set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000004', true);
DO $removed_friend_profile$
DECLARE v_count integer;
BEGIN
  SELECT count(*) INTO v_count
  FROM public.get_visible_profile('00000000-0000-0000-0000-000000000001'::uuid);
  IF v_count <> 0 THEN
    RAISE EXCEPTION 'Removed friend retained access to a private profile';
  END IF;
END;
$removed_friend_profile$;
COMMIT;

BEGIN;
SET LOCAL ROLE authenticated;
SELECT pg_catalog.set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000001', true);
DO $private_profile_owner$
DECLARE v_count integer;
BEGIN
  SELECT count(*) INTO v_count
  FROM public.get_visible_profile('00000000-0000-0000-0000-000000000001'::uuid);
  IF v_count <> 1 THEN
    RAISE EXCEPTION 'Profile owner cannot read their own private profile';
  END IF;
END;
$private_profile_owner$;
COMMIT;

BEGIN;
SET LOCAL ROLE anon;
SELECT pg_catalog.set_config('request.jwt.claim.sub', '', true);
DO $private_profile_anonymous$
DECLARE v_count integer;
BEGIN
  SELECT count(*) INTO v_count
  FROM public.get_visible_profile('00000000-0000-0000-0000-000000000001'::uuid);
  IF v_count <> 0 THEN
    RAISE EXCEPTION 'Anonymous viewer read a private profile';
  END IF;
END;
$private_profile_anonymous$;
COMMIT;

DO $social_acl$
BEGIN
 IF pg_catalog.has_function_privilege('anon','public.follow_user(uuid)','EXECUTE')
    OR pg_catalog.has_function_privilege('anon','public.send_friend_request(uuid)','EXECUTE')
    OR pg_catalog.has_function_privilege('anon','public.get_social_relationship(uuid)','EXECUTE') THEN
   RAISE EXCEPTION 'anon can execute a social API function';
 END IF;
 IF NOT pg_catalog.has_function_privilege('anon','public.get_visible_profile(uuid)','EXECUTE')
    OR NOT pg_catalog.has_function_privilege('authenticated','public.get_visible_profile(uuid)','EXECUTE') THEN
   RAISE EXCEPTION 'authorized profile-read RPC is not granted to its intended roles';
 END IF;
 IF pg_catalog.has_function_privilege('authenticated','public.are_users_friends(uuid, uuid)','EXECUTE')
    OR pg_catalog.has_function_privilege('authenticated','public.can_view_profile(uuid)','EXECUTE') THEN
   RAISE EXCEPTION 'Internal helper is exposed to browser roles';
 END IF;
 IF pg_catalog.has_table_privilege('anon','public.user_follows','SELECT')
    OR pg_catalog.has_table_privilege('anon','public.user_friend_requests','SELECT')
    OR pg_catalog.has_table_privilege('anon','public.user_friendships','SELECT') THEN
   RAISE EXCEPTION 'anon can read social relationship tables';
 END IF;
 IF pg_catalog.has_table_privilege('authenticated','public.user_follows','INSERT')
    OR pg_catalog.has_table_privilege('authenticated','public.user_follows','UPDATE')
    OR pg_catalog.has_table_privilege('authenticated','public.user_friend_requests','INSERT')
    OR pg_catalog.has_table_privilege('authenticated','public.user_friend_requests','UPDATE')
    OR pg_catalog.has_table_privilege('authenticated','public.user_friendships','INSERT')
    OR pg_catalog.has_table_privilege('authenticated','public.user_friendships','DELETE') THEN
   RAISE EXCEPTION 'Browser roles have direct write access to social tables';
 END IF;
END;
$social_acl$;
SELECT pg_catalog.set_config('request.jwt.claim.sub', '', false);



-- D-083: evidence review is an independent delegated permission.
-- This dedicated active fixture is separate from the earlier challenge,
-- which has already been completed by the XP-ledger regression tests.
INSERT INTO public.challenges (
  id, title, owner_user_id, start_date, end_date, visibility, status,
  join_mode, max_members, member_count
) VALUES (
  '10000000-0000-0000-0000-000000000003',
  'Completion review test',
  '00000000-0000-0000-0000-000000000001',
  CURRENT_DATE - 1, CURRENT_DATE + 7,
  'public', 'active', 'open', 10, 4
);

INSERT INTO public.challenge_members (challenge_id,user_id,role,permissions) VALUES
  ('10000000-0000-0000-0000-000000000003','00000000-0000-0000-0000-000000000001','owner',ARRAY[]::text[]),
  ('10000000-0000-0000-0000-000000000003','00000000-0000-0000-0000-000000000002','assistant',ARRAY['manage_rules','manage_join_requests']::text[]),
  ('10000000-0000-0000-0000-000000000003','00000000-0000-0000-0000-000000000003','moderator',ARRAY['moderate_posts']::text[]),
  ('10000000-0000-0000-0000-000000000003','00000000-0000-0000-0000-000000000004','member',ARRAY[]::text[]);

INSERT INTO public.habits (
  id,challenge_id,habit_key,name,description,sort_order,is_fasting,points,
  is_required,is_active,active_from,active_until
) VALUES (
  '30000000-0000-0000-0000-000000000002',
  '10000000-0000-0000-0000-000000000003',
  'review_goal','Review goal','Evidence review fixture',1,false,7,true,true,
  CURRENT_DATE - 1,NULL
);

BEGIN;
SET LOCAL ROLE authenticated;
SELECT pg_catalog.set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000001', true);
SELECT public.set_challenge_completion_review(
  '10000000-0000-0000-0000-000000000003'::uuid, true
);
COMMIT;

-- Evidence is mandatory when the challenge requires review. A forged
-- client-supplied status/reviewer is overwritten by the BEFORE trigger.
BEGIN;
SET LOCAL ROLE authenticated;
SELECT pg_catalog.set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000004', true);
SELECT public.test_expect_sqlstate(
  'INSERT INTO public.habit_completions (challenge_id,user_id,habit_id,log_date) VALUES (''10000000-0000-0000-0000-000000000003''::uuid,''00000000-0000-0000-0000-000000000004''::uuid,''30000000-0000-0000-0000-000000000002''::uuid,CURRENT_DATE - 1)',
  ARRAY['P0001']::text[]
);
INSERT INTO public.habit_completions (
  challenge_id,user_id,habit_id,log_date,evidence_note,review_status,reviewed_by,reviewed_at
) VALUES (
  '10000000-0000-0000-0000-000000000003',
  '00000000-0000-0000-0000-000000000004',
  '30000000-0000-0000-0000-000000000002',
  CURRENT_DATE - 1,
  'أنجزت الهدف وأرفقت وصفاً نصياً لما قمت به.',
  'approved',
  '00000000-0000-0000-0000-000000000004',
  pg_catalog.now()
);
SELECT id AS d083_member_completion_id
FROM public.habit_completions
WHERE challenge_id='10000000-0000-0000-0000-000000000003'
  AND user_id='00000000-0000-0000-0000-000000000004'
  AND habit_id='30000000-0000-0000-0000-000000000002'
  AND log_date=CURRENT_DATE - 1
\gset
SELECT pg_catalog.set_config('test.d083_member_completion_id', :'d083_member_completion_id', true);
DO $d083_pending_insert$
DECLARE v_status text; v_points integer; v_reviewer uuid; v_reviewed_at timestamptz; v_id uuid;
BEGIN
  v_id := NULLIF(pg_catalog.current_setting('test.d083_member_completion_id', true), '')::uuid;
  SELECT review_status,points_awarded,reviewed_by,reviewed_at
  INTO v_status,v_points,v_reviewer,v_reviewed_at
  FROM public.habit_completions
  WHERE id = v_id;
  IF v_status <> 'pending' OR v_points <> 7 OR v_reviewer IS NOT NULL OR v_reviewed_at IS NOT NULL THEN
    RAISE EXCEPTION 'Client could forge review status, reviewer or frozen points';
  END IF;
END;
$d083_pending_insert$;
SELECT public.test_expect_sqlstate(
  pg_catalog.format('SELECT public.get_completion_review_queue(%L::uuid)', '10000000-0000-0000-0000-000000000003'),
  ARRAY['P0001']::text[]
);
SELECT public.test_expect_sqlstate(
  pg_catalog.format('SELECT public.review_habit_completion(%L::uuid,true,'''')', :'d083_member_completion_id'),
  ARRAY['P0001']::text[]
);
COMMIT;

-- A manage_rules assistant does not inherit review authority.
BEGIN;
SET LOCAL ROLE authenticated;
SELECT pg_catalog.set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000002', true);
SELECT public.test_expect_sqlstate(
  pg_catalog.format('SELECT public.review_habit_completion(%L::uuid,true,'''')', :'d083_member_completion_id'),
  ARRAY['P0001']::text[]
);
COMMIT;

-- The owner delegates the review permission explicitly; the assistant can
-- then view the queue and approve another member's evidence.
BEGIN;
SET LOCAL ROLE authenticated;
SELECT pg_catalog.set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000001', true);
SELECT public.set_challenge_member_access(
  '10000000-0000-0000-0000-000000000003'::uuid,
  '00000000-0000-0000-0000-000000000002'::uuid,
  'assistant',
  ARRAY['manage_rules','manage_join_requests','review_completions']::text[]
);
COMMIT;

BEGIN;
SET LOCAL ROLE authenticated;
SELECT pg_catalog.set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000002', true);
SELECT pg_catalog.set_config('test.d083_member_completion_id', :'d083_member_completion_id', true);
DO $d083_assistant_queue$
DECLARE v_count integer; v_id uuid;
BEGIN
  v_id := NULLIF(pg_catalog.current_setting('test.d083_member_completion_id', true), '')::uuid;
  SELECT COUNT(*) INTO v_count
  FROM public.get_completion_review_queue('10000000-0000-0000-0000-000000000003'::uuid)
  WHERE completion_id = v_id;
  IF v_count <> 1 THEN
    RAISE EXCEPTION 'Explicit reviewer could not view the pending evidence';
  END IF;
END;
$d083_assistant_queue$;
SELECT public.review_habit_completion(:'d083_member_completion_id'::uuid,true,'مقبول');
COMMIT;

-- The approved evidence now contributes the frozen points; the reviewer is
-- recorded, and no pending item remains for that completion.
BEGIN;
SET LOCAL ROLE authenticated;
SELECT pg_catalog.set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000004', true);
SELECT pg_catalog.set_config('test.d083_member_completion_id', :'d083_member_completion_id', true);
DO $d083_approved_points$
DECLARE v_status text; v_reviewer uuid; v_points integer; v_total integer; v_count integer; v_id uuid;
BEGIN
  v_id := NULLIF(pg_catalog.current_setting('test.d083_member_completion_id', true), '')::uuid;
  SELECT review_status,reviewed_by,points_awarded
  INTO v_status,v_reviewer,v_points
  FROM public.habit_completions
  WHERE id=v_id;
  IF v_status <> 'approved' OR v_reviewer <> '00000000-0000-0000-0000-000000000002'::uuid OR v_points <> 7 THEN
    RAISE EXCEPTION 'Review approval did not persist the decision and original points';
  END IF;
  SELECT points,habits_done INTO v_total,v_count
  FROM public.get_challenge_leaderboard('10000000-0000-0000-0000-000000000003'::uuid)
  WHERE user_id='00000000-0000-0000-0000-000000000004';
  IF v_total <> 7 OR v_count <> 1 THEN
    RAISE EXCEPTION 'Approved evidence was not added to competition exactly once';
  END IF;
END;
$d083_approved_points$;
COMMIT;

-- A reviewer can also reject evidence; a rejected row remains outside the leaderboard.
BEGIN;
SET LOCAL ROLE authenticated;
SELECT pg_catalog.set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000003', true);
INSERT INTO public.habit_completions (
  challenge_id,user_id,habit_id,log_date,evidence_note
) VALUES (
  '10000000-0000-0000-0000-000000000003',
  '00000000-0000-0000-0000-000000000003',
  '30000000-0000-0000-0000-000000000002',
  CURRENT_DATE - 1,
  'أنجزت الهدف وأقدّم هذا الوصف للمراجعة.'
);
SELECT id AS d083_rejected_completion_id
FROM public.habit_completions
WHERE challenge_id='10000000-0000-0000-0000-000000000003'
  AND user_id='00000000-0000-0000-0000-000000000003'
  AND habit_id='30000000-0000-0000-0000-000000000002'
  AND log_date=CURRENT_DATE - 1
\gset
COMMIT;

BEGIN;
SET LOCAL ROLE authenticated;
SELECT pg_catalog.set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000001', true);
SELECT public.review_habit_completion(:'d083_rejected_completion_id'::uuid,false,'الإثبات غير كافٍ');
COMMIT;

BEGIN;
SET LOCAL ROLE authenticated;
SELECT pg_catalog.set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000001', true);
SELECT pg_catalog.set_config('test.d083_rejected_completion_id', :'d083_rejected_completion_id', true);
DO $d083_rejected_points$
DECLARE v_status text; v_total integer; v_count integer;
BEGIN
  SELECT review_status INTO v_status
  FROM public.habit_completions
  WHERE id = NULLIF(pg_catalog.current_setting('test.d083_rejected_completion_id', true), '')::uuid;
  IF v_status <> 'rejected' THEN
    RAISE EXCEPTION 'Reviewer rejection was not persisted';
  END IF;
  SELECT points,habits_done INTO v_total,v_count
  FROM public.get_challenge_leaderboard('10000000-0000-0000-0000-000000000003'::uuid)
  WHERE user_id='00000000-0000-0000-0000-000000000003';
  IF v_total <> 0 OR v_count <> 0 THEN
    RAISE EXCEPTION 'Rejected evidence contributed to competition points';
  END IF;
END;
$d083_rejected_points$;
COMMIT;

-- The challenge owner may not review their own completion, even though the
-- owner has all challenge permissions implicitly.
BEGIN;
SET LOCAL ROLE authenticated;
SELECT pg_catalog.set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000001', true);
INSERT INTO public.habit_completions (
  challenge_id,user_id,habit_id,log_date,evidence_note
) VALUES (
  '10000000-0000-0000-0000-000000000003',
  '00000000-0000-0000-0000-000000000001',
  '30000000-0000-0000-0000-000000000002',
  CURRENT_DATE - 1,
  'إنجاز المالك الذي لا يجوز له اعتماده بنفسه.'
);
SELECT id AS d083_owner_completion_id
FROM public.habit_completions
WHERE challenge_id='10000000-0000-0000-0000-000000000003'
  AND user_id='00000000-0000-0000-0000-000000000001'
  AND habit_id='30000000-0000-0000-0000-000000000002'
  AND log_date=CURRENT_DATE - 1
\gset
SELECT pg_catalog.set_config('test.d083_owner_completion_id', :'d083_owner_completion_id', true);
DO $d083_owner_self_review$
DECLARE v_id uuid;
BEGIN
  v_id := NULLIF(pg_catalog.current_setting('test.d083_owner_completion_id', true), '')::uuid;
  PERFORM public.test_expect_sqlstate(
    pg_catalog.format('SELECT public.review_habit_completion(%L::uuid,true,'''')', v_id),
    ARRAY['P0001']::text[]
  );
END;
$d083_owner_self_review$;
COMMIT;

-- A moderator without review_completions cannot review another user's evidence.
BEGIN;
SET LOCAL ROLE authenticated;
SELECT pg_catalog.set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000003', true);
SELECT public.test_expect_sqlstate(
  pg_catalog.format('SELECT public.review_habit_completion(%L::uuid,true,'''')', :'d083_member_completion_id'),
  ARRAY['P0001']::text[]
);
COMMIT;



-- D-028: notification data, recipient isolation, preferences and event hooks.
DO $notification_acl$
BEGIN
  IF pg_catalog.has_table_privilege('anon', 'public.user_notifications', 'SELECT')
     OR pg_catalog.has_table_privilege('authenticated', 'public.user_notifications', 'INSERT')
     OR pg_catalog.has_table_privilege('authenticated', 'public.user_notifications', 'UPDATE')
     OR pg_catalog.has_table_privilege('authenticated', 'public.notification_preferences', 'UPDATE') THEN
    RAISE EXCEPTION 'Browser roles have direct notification write/read access';
  END IF;
  IF pg_catalog.has_function_privilege('anon', 'public.get_my_notifications(integer)', 'EXECUTE')
     OR pg_catalog.has_function_privilege('anon', 'public.mark_notification_read(uuid)', 'EXECUTE')
     OR pg_catalog.has_function_privilege('anon', 'public.set_notification_preference(text,boolean)', 'EXECUTE') THEN
    RAISE EXCEPTION 'Anonymous role can execute an authenticated notification RPC';
  END IF;
END;
$notification_acl$;

-- Existing accounts receive the quiet defaults; users can opt into comments.
BEGIN;
SET LOCAL ROLE authenticated;
SELECT pg_catalog.set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000001', true);
DO $notification_defaults$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM public.get_my_notification_preferences()
    WHERE preference_key = 'join_requests' AND enabled
  ) THEN
    RAISE EXCEPTION 'Join request notifications should be enabled by default';
  END IF;
  IF EXISTS (
    SELECT 1 FROM public.get_my_notification_preferences()
    WHERE preference_key = 'comments' AND enabled
  ) THEN
    RAISE EXCEPTION 'Comment notifications should be disabled by default';
  END IF;
END;
$notification_defaults$;
SELECT public.set_notification_preference('comments', true);
COMMIT;

-- Create a small, isolated fixture to exercise join requests and comments.
INSERT INTO public.challenges (
  id, title, owner_user_id, start_date, end_date, visibility, status,
  join_mode, max_members, member_count
) VALUES (
  '10000000-0000-0000-0000-000000000004',
  'Notification test challenge',
  '00000000-0000-0000-0000-000000000001',
  CURRENT_DATE - 1, CURRENT_DATE + 7, 'public', 'active', 'approval', 10, 2
);

INSERT INTO public.habits (
  id,challenge_id,habit_key,name,description,sort_order,is_fasting,points,
  is_required,is_active,active_from,active_until
) VALUES (
  '30000000-0000-0000-0000-000000000004',
  '10000000-0000-0000-0000-000000000004',
  'notification_goal','Notification goal','Notification test fixture',1,false,5,true,true,
  CURRENT_DATE - 1,NULL
);

INSERT INTO public.challenge_members (challenge_id, user_id, role, permissions) VALUES
  ('10000000-0000-0000-0000-000000000004','00000000-0000-0000-0000-000000000001','owner',ARRAY[]::text[]),
  ('10000000-0000-0000-0000-000000000004','00000000-0000-0000-0000-000000000002','assistant',ARRAY['manage_join_requests']::text[]),
  ('10000000-0000-0000-0000-000000000004','00000000-0000-0000-0000-000000000004','member',ARRAY[]::text[]);

INSERT INTO public.challenge_posts (id, challenge_id, author_id, content) VALUES (
  '20000000-0000-0000-0000-000000000005',
  '10000000-0000-0000-0000-000000000004',
  '00000000-0000-0000-0000-000000000001',
  'Post for notification test'
);

-- User 5 requests to join. The owner and explicitly delegated assistant receive it.
BEGIN;
SET LOCAL ROLE authenticated;
SELECT pg_catalog.set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000005', true);
SELECT public.request_join_challenge(
  '10000000-0000-0000-0000-000000000004'::uuid,
  'Please let me join'
) AS d028_join_request_id \gset
COMMIT;

BEGIN;
SET LOCAL ROLE authenticated;
SELECT pg_catalog.set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000001', true);
DO $notification_owner_join_request$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM public.get_my_notifications(50)
    WHERE notification_type = 'join_request'
      AND challenge_id = '10000000-0000-0000-0000-000000000004'::uuid
      AND NOT is_read
  ) THEN
    RAISE EXCEPTION 'Challenge owner did not receive the join-request notification';
  END IF;
END;
$notification_owner_join_request$;
COMMIT;

BEGIN;
SET LOCAL ROLE authenticated;
SELECT pg_catalog.set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000002', true);
DO $notification_assistant_join_request$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM public.get_my_notifications(50)
    WHERE notification_type = 'join_request'
      AND challenge_id = '10000000-0000-0000-0000-000000000004'::uuid
  ) THEN
    RAISE EXCEPTION 'Delegated join-request manager did not receive a notification';
  END IF;
END;
$notification_assistant_join_request$;
COMMIT;

-- The owner approves; only the requester receives the decision notification.
BEGIN;
SET LOCAL ROLE authenticated;
SELECT pg_catalog.set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000001', true);
SELECT public.review_challenge_join_request(:'d028_join_request_id'::uuid, true);
COMMIT;

BEGIN;
SET LOCAL ROLE authenticated;
SELECT pg_catalog.set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000005', true);
DO $notification_join_result$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM public.get_my_notifications(50)
    WHERE notification_type = 'join_result'
      AND challenge_id = '10000000-0000-0000-0000-000000000004'::uuid
      AND NOT is_read
  ) THEN
    RAISE EXCEPTION 'Requester did not receive the join decision';
  END IF;
END;
$notification_join_result$;
COMMIT;

-- User 2 has comments disabled by default. Their participation in a thread
-- must not create a comment notification for them later.
BEGIN;
SET LOCAL ROLE authenticated;
SELECT pg_catalog.set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000002', true);
INSERT INTO public.challenge_comments (
  post_id, challenge_id, author_id, content
) VALUES (
  '20000000-0000-0000-0000-000000000005',
  '10000000-0000-0000-0000-000000000004',
  '00000000-0000-0000-0000-000000000002',
  'First thread comment; comments are disabled for this user'
);
COMMIT;

-- A comment can notify the post author and the writer's other thread participants.
BEGIN;
SET LOCAL ROLE authenticated;
SELECT pg_catalog.set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000004', true);
INSERT INTO public.challenge_comments (
  post_id, challenge_id, author_id, content
) VALUES (
  '20000000-0000-0000-0000-000000000005',
  '10000000-0000-0000-0000-000000000004',
  '00000000-0000-0000-0000-000000000004',
  'A comment for the notification integration test'
);
COMMIT;

BEGIN;
SET LOCAL ROLE authenticated;
SELECT pg_catalog.set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000001', true);
SELECT id AS d028_comment_notification_id
FROM public.get_my_notifications(50)
WHERE notification_type = 'comment'
  AND challenge_id = '10000000-0000-0000-0000-000000000004'::uuid
ORDER BY created_at DESC
LIMIT 1 \gset

-- A different account cannot mark the owner's notification as read.
COMMIT;
BEGIN;
SET LOCAL ROLE authenticated;
SELECT pg_catalog.set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000004', true);
SELECT pg_catalog.set_config('test.d028_comment_notification_id', :'d028_comment_notification_id', true);
DO $notification_read_isolation$
DECLARE
  v_changed boolean;
  v_notification_id uuid := NULLIF(pg_catalog.current_setting('test.d028_comment_notification_id', true), '')::uuid;
BEGIN
  v_changed := public.mark_notification_read(v_notification_id);
  IF v_changed THEN
    RAISE EXCEPTION 'A non-recipient marked another account notification as read';
  END IF;
END;
$notification_read_isolation$;
COMMIT;

BEGIN;
SET LOCAL ROLE authenticated;
SELECT pg_catalog.set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000001', true);
SELECT public.mark_notification_read(:'d028_comment_notification_id'::uuid);
SELECT pg_catalog.set_config('test.d028_comment_notification_id', :'d028_comment_notification_id', true);
DO $notification_read_state$
DECLARE
  v_notification_id uuid := NULLIF(pg_catalog.current_setting('test.d028_comment_notification_id', true), '')::uuid;
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM public.get_my_notifications(50)
    WHERE id = v_notification_id AND is_read
  ) THEN
    RAISE EXCEPTION 'Recipient could not mark their own notification as read';
  END IF;
END;
$notification_read_state$;
COMMIT;

-- New friend requests and acceptances create private social notifications.
BEGIN;
SET LOCAL ROLE authenticated;
SELECT pg_catalog.set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000004', true);
SELECT public.send_friend_request('00000000-0000-0000-0000-000000000005'::uuid);
COMMIT;

BEGIN;
SET LOCAL ROLE authenticated;
SELECT pg_catalog.set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000005', true);
DO $notification_friend_request$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM public.get_my_notifications(50)
    WHERE notification_type = 'friend_request'
  ) THEN
    RAISE EXCEPTION 'Friend-request recipient did not receive a notification';
  END IF;
END;
$notification_friend_request$;
COMMIT;

-- Challenge extension is delivered to members, but never leaks to outsiders.
UPDATE public.challenges
SET end_date = end_date + 2
WHERE id = '10000000-0000-0000-0000-000000000004';

BEGIN;
SET LOCAL ROLE authenticated;
SELECT pg_catalog.set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000004', true);
DO $notification_extension$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM public.get_my_notifications(50)
    WHERE notification_type = 'challenge_extended'
      AND challenge_id = '10000000-0000-0000-0000-000000000004'::uuid
  ) THEN
    RAISE EXCEPTION 'Challenge member did not receive extension notification';
  END IF;
END;
$notification_extension$;
COMMIT;

-- The opt-out is respected for a user who participated in the same thread.
BEGIN;
SET LOCAL ROLE authenticated;
SELECT pg_catalog.set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000002', true);
DO $notification_comment_opt_out$
BEGIN
  IF EXISTS (
    SELECT 1 FROM public.get_my_notifications(50)
    WHERE notification_type = 'comment'
      AND challenge_id = '10000000-0000-0000-0000-000000000004'::uuid
  ) THEN
    RAISE EXCEPTION 'Comment notification was created despite the recipient opting out';
  END IF;
END;
$notification_comment_opt_out$;
COMMIT;

-- The participant receives the D-083 review decision generated by the secure RPC.
BEGIN;
SET LOCAL ROLE authenticated;
SELECT pg_catalog.set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000004', true);
DO $notification_review_decision$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM public.get_my_notifications(50)
    WHERE notification_type = 'review_decision'
      AND challenge_id = '10000000-0000-0000-0000-000000000003'::uuid
  ) THEN
    RAISE EXCEPTION 'Participant did not receive the completion review decision';
  END IF;
END;
$notification_review_decision$;
COMMIT;

-- The manager can complete a challenge and members receive the announcement.
BEGIN;
SET LOCAL ROLE authenticated;
SELECT pg_catalog.set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000001', true);
SELECT public.set_challenge_status(
  '10000000-0000-0000-0000-000000000004'::uuid, 'completed'
);
COMMIT;

BEGIN;
SET LOCAL ROLE authenticated;
SELECT pg_catalog.set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000004', true);
DO $notification_challenge_completed$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM public.get_my_notifications(50)
    WHERE notification_type = 'challenge_completed'
      AND challenge_id = '10000000-0000-0000-0000-000000000004'::uuid
  ) THEN
    RAISE EXCEPTION 'Challenge member did not receive the completion announcement';
  END IF;
END;
$notification_challenge_completed$;
COMMIT;

-- D- community: replies stay in one thread and likes are member-scoped.
DO $community_reaction_acl$
BEGIN
  IF pg_catalog.has_table_privilege('anon','public.challenge_post_reactions','SELECT')
     OR pg_catalog.has_table_privilege('authenticated','public.challenge_post_reactions','SELECT')
     OR pg_catalog.has_table_privilege('authenticated','public.challenge_post_reactions','INSERT')
     OR pg_catalog.has_table_privilege('authenticated','public.challenge_post_reactions','DELETE') THEN
    RAISE EXCEPTION 'Browser roles have direct access to raw post reaction rows';
  END IF;
  IF pg_catalog.has_function_privilege('anon','public.get_challenge_post_reaction_summary(uuid,uuid[])','EXECUTE')
     OR pg_catalog.has_function_privilege('anon','public.toggle_challenge_post_reaction(uuid)','EXECUTE') THEN
    RAISE EXCEPTION 'Anonymous role can execute a community reaction RPC';
  END IF;
END;
$community_reaction_acl$;

-- User 1 owns the post and writes the root comment. User 4 replies.
BEGIN;
SET LOCAL ROLE authenticated;
SELECT pg_catalog.set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000001', true);
INSERT INTO public.challenge_comments (
  post_id,challenge_id,author_id,parent_comment_id,content
) VALUES (
  '20000000-0000-0000-0000-000000000005',
  '10000000-0000-0000-0000-000000000004',
  '00000000-0000-0000-0000-000000000001',
  NULL,
  'A root comment for the reply test'
);
SELECT id AS d028_root_comment_id
FROM public.challenge_comments
WHERE challenge_id='10000000-0000-0000-0000-000000000004'::uuid
  AND author_id='00000000-0000-0000-0000-000000000001'::uuid
  AND content='A root comment for the reply test'
\gset
SELECT pg_catalog.set_config('test.d028_root_comment_id', :'d028_root_comment_id', false);
COMMIT;

BEGIN;
SET LOCAL ROLE authenticated;
SELECT pg_catalog.set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000004', true);
INSERT INTO public.challenge_comments (
  post_id,challenge_id,author_id,parent_comment_id,content
) VALUES (
  '20000000-0000-0000-0000-000000000005',
  '10000000-0000-0000-0000-000000000004',
  '00000000-0000-0000-0000-000000000004',
  NULLIF(pg_catalog.current_setting('test.d028_root_comment_id',true),'')::uuid,
  'A reply to the root comment'
);
SELECT id AS d028_reply_comment_id
FROM public.challenge_comments
WHERE challenge_id='10000000-0000-0000-0000-000000000004'::uuid
  AND author_id='00000000-0000-0000-0000-000000000004'::uuid
  AND content='A reply to the root comment'
\gset
SELECT pg_catalog.set_config('test.d028_reply_comment_id', :'d028_reply_comment_id', false);
SELECT public.test_expect_sqlstate(
  pg_catalog.format(
    'INSERT INTO public.challenge_comments(post_id,challenge_id,author_id,parent_comment_id,content) VALUES (%L::uuid,%L::uuid,%L::uuid,%L::uuid,%L)',
    '20000000-0000-0000-0000-000000000005',
    '10000000-0000-0000-0000-000000000004',
    '00000000-0000-0000-0000-000000000004',
    :'d028_reply_comment_id',
    'Nested reply should be rejected'
  ),
  ARRAY['P0001']::text[]
);
COMMIT;

-- The post author receives the reply notification; the existing comments preference controls it.
BEGIN;
SET LOCAL ROLE authenticated;
SELECT pg_catalog.set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000001', true);
DO $community_reply_notification$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM public.get_my_notifications(50)
    WHERE notification_type='comment'
      AND entity_type='comment'
      AND entity_id=NULLIF(pg_catalog.current_setting('test.d028_reply_comment_id',true),'')::uuid
  ) THEN
    RAISE EXCEPTION 'Post author did not receive the reply notification';
  END IF;
END;
$community_reply_notification$;
COMMIT;

-- A member can toggle their own reaction; only aggregate data is returned.
BEGIN;
SET LOCAL ROLE authenticated;
SELECT pg_catalog.set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000004', true);
DO $community_reaction_toggle$
DECLARE
  v_added boolean;
  v_removed boolean;
  v_count integer;
  v_reacted boolean;
BEGIN
  v_added := public.toggle_challenge_post_reaction('20000000-0000-0000-0000-000000000005'::uuid);
  IF NOT v_added THEN RAISE EXCEPTION 'First reaction toggle should add a like'; END IF;
  SELECT reaction_count,reacted_by_me INTO v_count,v_reacted
  FROM public.get_challenge_post_reaction_summary(
    '10000000-0000-0000-0000-000000000004'::uuid,
    ARRAY['20000000-0000-0000-0000-000000000005'::uuid]
  );
  IF v_count <> 1 OR NOT v_reacted THEN
    RAISE EXCEPTION 'Reaction summary did not include the current user';
  END IF;
  v_removed := public.toggle_challenge_post_reaction('20000000-0000-0000-0000-000000000005'::uuid);
  IF v_removed THEN RAISE EXCEPTION 'Second reaction toggle should remove the like'; END IF;
  SELECT reaction_count,reacted_by_me INTO v_count,v_reacted
  FROM public.get_challenge_post_reaction_summary(
    '10000000-0000-0000-0000-000000000004'::uuid,
    ARRAY['20000000-0000-0000-0000-000000000005'::uuid]
  );
  IF v_count <> 0 OR v_reacted THEN
    RAISE EXCEPTION 'Reaction summary did not reflect removal';
  END IF;
END;
$community_reaction_toggle$;
COMMIT;

BEGIN;
SET LOCAL ROLE authenticated;
SELECT pg_catalog.set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000001', true);
DO $community_reaction_notification$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM public.get_my_notifications(50)
    WHERE notification_type='post_reaction'
      AND entity_type='post'
      AND entity_id='20000000-0000-0000-0000-000000000005'::uuid
  ) THEN
    RAISE EXCEPTION 'Post author did not receive the reaction notification';
  END IF;
END;
$community_reaction_notification$;
COMMIT;

BEGIN;
SET LOCAL ROLE authenticated;
SELECT pg_catalog.set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000003', true);
SELECT public.test_expect_sqlstate(
  'SELECT * FROM public.get_challenge_post_reaction_summary(''10000000-0000-0000-0000-000000000004''::uuid,ARRAY[''20000000-0000-0000-0000-000000000005''::uuid])',
  ARRAY['P0001']::text[]
);
COMMIT;

-- Notification count and bulk-read remain scoped to the current user.
BEGIN;
SET LOCAL ROLE authenticated;
SELECT pg_catalog.set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-000000000001', true);
DO $notification_bulk_read$
DECLARE v_before integer; v_changed integer; v_after integer;
BEGIN
  v_before := public.get_unread_notification_count();
  v_changed := public.mark_all_notifications_read();
  v_after := public.get_unread_notification_count();
  IF v_before > 0 AND v_changed = 0 THEN
    RAISE EXCEPTION 'Bulk mark-read did not update unread notifications';
  END IF;
  IF v_after <> 0 THEN
    RAISE EXCEPTION 'Unread notification count did not reach zero after bulk read';
  END IF;
END;
$notification_bulk_read$;
COMMIT;


DROP FUNCTION public.test_expect_sqlstate(text, text[]);

\echo 'PASS: isolated PostgreSQL migration and authorization integration tests'
