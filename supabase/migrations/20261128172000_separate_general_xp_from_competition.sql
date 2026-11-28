-- D-019: keep general XP separate from challenge competition points.
-- Record potential XP events without assigning numeric values the product
-- owner has not approved. This migration is additive and preserves all rows.

CREATE TABLE IF NOT EXISTS public.user_xp_ledger (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  source_type text NOT NULL
    CHECK (source_type IN ('challenge_completion', 'achievement')),
  source_key text NOT NULL CHECK (pg_catalog.char_length(source_key) > 0),
  xp_amount integer,
  status text NOT NULL DEFAULT 'pending_policy'
    CHECK (status IN ('pending_policy', 'awarded')),
  created_at timestamptz NOT NULL DEFAULT pg_catalog.now(),
  awarded_at timestamptz,
  CONSTRAINT user_xp_ledger_source_unique
    UNIQUE (user_id, source_type, source_key),
  CONSTRAINT user_xp_ledger_award_state_check
    CHECK (
      (status = 'pending_policy' AND xp_amount IS NULL AND awarded_at IS NULL)
      OR
      (status = 'awarded' AND xp_amount IS NOT NULL AND xp_amount > 0 AND awarded_at IS NOT NULL)
    )
);

CREATE INDEX IF NOT EXISTS idx_user_xp_ledger_user_created
  ON public.user_xp_ledger (user_id, created_at DESC);

ALTER TABLE public.user_xp_ledger ENABLE ROW LEVEL SECURITY;

-- Read-only for the account owner. No client role may award, edit or delete XP.
REVOKE ALL PRIVILEGES ON TABLE public.user_xp_ledger
  FROM PUBLIC, anon, authenticated;
GRANT SELECT ON TABLE public.user_xp_ledger TO authenticated;

DROP POLICY IF EXISTS user_xp_ledger_select_own
  ON public.user_xp_ledger;

CREATE POLICY user_xp_ledger_select_own
  ON public.user_xp_ledger
  FOR SELECT
  TO authenticated
  USING (user_id = (SELECT auth.uid()));

-- Record one idempotent candidate event on challenge completion. These rows
-- remain pending and do not credit XP until eligibility and values are approved.
CREATE OR REPLACE FUNCTION public.capture_challenge_completion_xp_events()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
  IF NEW.status = 'completed'
     AND OLD.status IS DISTINCT FROM 'completed' THEN
    INSERT INTO public.user_xp_ledger (
      user_id, source_type, source_key, xp_amount, status
    )
    SELECT
      member_row.user_id,
      'challenge_completion',
      NEW.id::text,
      NULL,
      'pending_policy'
    FROM public.challenge_members AS member_row
    WHERE member_row.challenge_id = NEW.id
    ON CONFLICT (user_id, source_type, source_key) DO NOTHING;
  END IF;

  RETURN NEW;
END;
$function$;

REVOKE ALL ON FUNCTION public.capture_challenge_completion_xp_events()
  FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS challenges_capture_xp_completion
  ON public.challenges;

CREATE TRIGGER challenges_capture_xp_completion
  AFTER UPDATE OF status ON public.challenges
  FOR EACH ROW
  EXECUTE FUNCTION public.capture_challenge_completion_xp_events();

-- Achievements are candidate bonus milestones under D-019, not numeric awards.
CREATE OR REPLACE FUNCTION public.capture_achievement_xp_event()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
  INSERT INTO public.user_xp_ledger (
    user_id, source_type, source_key, xp_amount, status
  )
  VALUES (
    NEW.user_id,
    'achievement',
    NEW.achievement_key,
    NULL,
    'pending_policy'
  )
  ON CONFLICT (user_id, source_type, source_key) DO NOTHING;

  RETURN NEW;
END;
$function$;

REVOKE ALL ON FUNCTION public.capture_achievement_xp_event()
  FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS user_achievements_capture_xp_event
  ON public.user_achievements;

CREATE TRIGGER user_achievements_capture_xp_event
  AFTER INSERT ON public.user_achievements
  FOR EACH ROW
  EXECUTE FUNCTION public.capture_achievement_xp_event();

-- Backfill event provenance only. Existing users receive no XP from this step.
INSERT INTO public.user_xp_ledger (
  user_id, source_type, source_key, xp_amount, status
)
SELECT
  member_row.user_id,
  'challenge_completion',
  challenge_row.id::text,
  NULL,
  'pending_policy'
FROM public.challenges AS challenge_row
JOIN public.challenge_members AS member_row
  ON member_row.challenge_id = challenge_row.id
WHERE challenge_row.status = 'completed'
ON CONFLICT (user_id, source_type, source_key) DO NOTHING;

INSERT INTO public.user_xp_ledger (
  user_id, source_type, source_key, xp_amount, status
)
SELECT
  achievement_row.user_id,
  'achievement',
  achievement_row.achievement_key,
  NULL,
  'pending_policy'
FROM public.user_achievements AS achievement_row
ON CONFLICT (user_id, source_type, source_key) DO NOTHING;

-- Continue granting real achievement badges, but never use competition points
-- as XP or issue an XP-threshold badge whose value has not been approved.
CREATE OR REPLACE FUNCTION public.refresh_user_achievements(p_user_id uuid)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_tasks integer;
  v_pages integer;
  v_best_streak integer;
BEGIN
  SELECT COUNT(*)::integer
  INTO v_tasks
  FROM public.habit_completions AS completion_row
  WHERE completion_row.user_id = p_user_id;

  SELECT COALESCE(SUM(reading_row.pages_read), 0)::integer
  INTO v_pages
  FROM public.reading_logs AS reading_row
  WHERE reading_row.user_id = p_user_id;

  WITH days AS (
    SELECT DISTINCT completion_row.log_date
    FROM public.habit_completions AS completion_row
    WHERE completion_row.user_id = p_user_id
  ),
  groups AS (
    SELECT
      day_row.log_date,
      day_row.log_date - (ROW_NUMBER() OVER (ORDER BY day_row.log_date))::integer AS group_key
    FROM days AS day_row
  ),
  streaks AS (
    SELECT COUNT(*)::integer AS streak_length
    FROM groups
    GROUP BY group_key
  )
  SELECT COALESCE(MAX(streak_row.streak_length), 0)
  INTO v_best_streak
  FROM streaks AS streak_row;

  IF v_tasks >= 1 THEN
    INSERT INTO public.user_achievements (user_id, achievement_key)
    VALUES (p_user_id, 'first_step')
    ON CONFLICT DO NOTHING;
  END IF;

  IF v_best_streak >= 7 THEN
    INSERT INTO public.user_achievements (user_id, achievement_key)
    VALUES (p_user_id, 'streak_7')
    ON CONFLICT DO NOTHING;
  END IF;

  IF v_best_streak >= 30 THEN
    INSERT INTO public.user_achievements (user_id, achievement_key)
    VALUES (p_user_id, 'streak_30')
    ON CONFLICT DO NOTHING;
  END IF;

  IF v_tasks >= 100 THEN
    INSERT INTO public.user_achievements (user_id, achievement_key)
    VALUES (p_user_id, 'tasks_100')
    ON CONFLICT DO NOTHING;
  END IF;

  IF v_pages >= 100 THEN
    INSERT INTO public.user_achievements (user_id, achievement_key)
    VALUES (p_user_id, 'pages_100')
    ON CONFLICT DO NOTHING;
  END IF;
END;
$function$;

REVOKE ALL ON FUNCTION public.refresh_user_achievements(uuid)
  FROM PUBLIC, anon, authenticated;

-- XP is derived only from explicitly awarded ledger rows. Competition points
-- remain in challenge leaderboards and are never added to general XP.
CREATE OR REPLACE FUNCTION public.get_my_progress()
RETURNS TABLE (
  xp integer,
  completed_tasks integer,
  active_days integer,
  pages_read integer,
  best_streak integer,
  achievements jsonb
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_uid uuid := (SELECT auth.uid());
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'يجب تسجيل الدخول أولاً';
  END IF;

  RETURN QUERY
  WITH task_totals AS (
    SELECT COUNT(*)::integer AS tasks
    FROM public.habit_completions AS completion_row
    WHERE completion_row.user_id = v_uid
  ),
  xp_totals AS (
    SELECT COALESCE(
      SUM(ledger_row.xp_amount) FILTER (WHERE ledger_row.status = 'awarded'),
      0
    )::integer AS xp
    FROM public.user_xp_ledger AS ledger_row
    WHERE ledger_row.user_id = v_uid
  ),
  reading_totals AS (
    SELECT COALESCE(SUM(reading_row.pages_read), 0)::integer AS pages
    FROM public.reading_logs AS reading_row
    WHERE reading_row.user_id = v_uid
  ),
  days AS (
    SELECT DISTINCT completion_row.log_date
    FROM public.habit_completions AS completion_row
    WHERE completion_row.user_id = v_uid
  ),
  groups AS (
    SELECT
      day_row.log_date,
      day_row.log_date - (ROW_NUMBER() OVER (ORDER BY day_row.log_date))::integer AS group_key
    FROM days AS day_row
  ),
  streaks AS (
    SELECT COUNT(*)::integer AS streak_length
    FROM groups
    GROUP BY group_key
  ),
  active AS (
    SELECT COUNT(*)::integer AS active_days
    FROM days
  )
  SELECT
    xp_row.xp,
    task_row.tasks,
    active_row.active_days,
    reading_row.pages,
    COALESCE((SELECT MAX(streak_row.streak_length) FROM streaks AS streak_row), 0),
    COALESCE(
      (
        SELECT pg_catalog.jsonb_agg(
          pg_catalog.jsonb_build_object(
            'key', achievement_row.achievement_key,
            'earned_at', achievement_row.earned_at
          )
          ORDER BY achievement_row.earned_at
        )
        FROM public.user_achievements AS achievement_row
        WHERE achievement_row.user_id = v_uid
      ),
      '[]'::jsonb
    )
  FROM task_totals AS task_row
  CROSS JOIN xp_totals AS xp_row
  CROSS JOIN active AS active_row
  CROSS JOIN reading_totals AS reading_row;
END;
$function$;

REVOKE ALL ON FUNCTION public.get_my_progress() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_my_progress() TO authenticated;
