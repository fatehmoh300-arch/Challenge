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

DROP FUNCTION public.test_expect_sqlstate(text, text[]);

\echo 'PASS: isolated PostgreSQL migration and authorization integration tests'
