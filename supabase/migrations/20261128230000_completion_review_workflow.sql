-- D-083: independent, challenge-scoped review of completion evidence.
-- Existing completions remain approved and retain their frozen historical points.

ALTER TABLE public.challenges
  ADD COLUMN IF NOT EXISTS require_completion_review boolean NOT NULL DEFAULT false;

-- The legacy table's primary key is composite. Add a stable UUID surrogate for
-- review queue actions without changing or deleting any historical completion.
ALTER TABLE public.habit_completions
  ADD COLUMN IF NOT EXISTS id uuid;

UPDATE public.habit_completions
SET id = pg_catalog.gen_random_uuid()
WHERE id IS NULL;

ALTER TABLE public.habit_completions
  ALTER COLUMN id SET DEFAULT pg_catalog.gen_random_uuid(),
  ALTER COLUMN id SET NOT NULL;

CREATE UNIQUE INDEX IF NOT EXISTS idx_habit_completions_id_unique
  ON public.habit_completions (id);

ALTER TABLE public.habit_completions
  ADD COLUMN IF NOT EXISTS evidence_note text,
  ADD COLUMN IF NOT EXISTS review_status text NOT NULL DEFAULT 'approved',
  ADD COLUMN IF NOT EXISTS reviewed_by uuid REFERENCES auth.users(id) ON DELETE SET NULL,
  ADD COLUMN IF NOT EXISTS reviewed_at timestamptz,
  ADD COLUMN IF NOT EXISTS reviewer_note text;

ALTER TABLE public.habit_completions
  DROP CONSTRAINT IF EXISTS habit_completions_review_status_check;
ALTER TABLE public.habit_completions
  ADD CONSTRAINT habit_completions_review_status_check
  CHECK (review_status IN ('approved', 'pending', 'rejected'));

ALTER TABLE public.habit_completions
  DROP CONSTRAINT IF EXISTS habit_completions_evidence_note_length_check;
ALTER TABLE public.habit_completions
  ADD CONSTRAINT habit_completions_evidence_note_length_check
  CHECK (evidence_note IS NULL OR char_length(evidence_note) <= 1500);

ALTER TABLE public.habit_completions
  DROP CONSTRAINT IF EXISTS habit_completions_reviewer_note_length_check;
ALTER TABLE public.habit_completions
  ADD CONSTRAINT habit_completions_reviewer_note_length_check
  CHECK (reviewer_note IS NULL OR char_length(reviewer_note) <= 500);

CREATE INDEX IF NOT EXISTS idx_habit_completions_review_queue
  ON public.habit_completions (challenge_id, review_status, created_at DESC);

COMMENT ON COLUMN public.challenges.require_completion_review IS
  'When true, new completion records require a text evidence note and independent review before contributing to competition points.';
COMMENT ON COLUMN public.habit_completions.review_status IS
  'approved completions count toward competition; pending and rejected records do not. Existing historical rows remain approved.';

-- The permission is explicit and independent from role labels, rule editing,
-- member management, and post moderation.
ALTER TABLE public.challenge_members
  DROP CONSTRAINT IF EXISTS challenge_members_permissions_check;
ALTER TABLE public.challenge_members
  ADD CONSTRAINT challenge_members_permissions_check
  CHECK (
    permissions <@ ARRAY[
      'manage_members',
      'manage_rules',
      'manage_join_requests',
      'moderate_posts',
      'publish_posts',
      'view_analytics',
      'complete_challenge',
      'archive_challenge',
      'review_completions'
    ]::text[]
  );

CREATE OR REPLACE FUNCTION public.set_challenge_member_access(
  p_challenge_id uuid,
  p_user_id uuid,
  p_role text,
  p_permissions text[]
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
  IF (SELECT auth.uid()) IS NULL THEN
    RAISE EXCEPTION 'يجب تسجيل الدخول أولاً';
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM public.challenges AS challenge_row
    WHERE challenge_row.id = p_challenge_id
      AND challenge_row.owner_user_id = (SELECT auth.uid())
  ) THEN
    RAISE EXCEPTION 'تعيين الأدوار والصلاحيات متاح لمالك التحدّي فقط';
  END IF;

  IF p_role IS NULL OR p_role NOT IN ('moderator', 'assistant', 'member') THEN
    RAISE EXCEPTION 'الدور غير صالح';
  END IF;

  IF COALESCE(p_permissions, ARRAY[]::text[]) <> ARRAY[]::text[]
     AND NOT (
       COALESCE(p_permissions, ARRAY[]::text[]) <@ ARRAY[
         'manage_members',
         'manage_rules',
         'manage_join_requests',
         'moderate_posts',
         'publish_posts',
         'view_analytics',
         'complete_challenge',
         'archive_challenge',
         'review_completions'
       ]::text[]
     ) THEN
    RAISE EXCEPTION 'تتضمن الصلاحيات قيمة غير معروفة';
  END IF;

  UPDATE public.challenge_members AS member_row
  SET role = p_role,
      permissions = COALESCE(p_permissions, ARRAY[]::text[])
  WHERE member_row.challenge_id = p_challenge_id
    AND member_row.user_id = p_user_id
    AND member_row.user_id <> (
      SELECT challenge_row.owner_user_id
      FROM public.challenges AS challenge_row
      WHERE challenge_row.id = p_challenge_id
    );

  IF NOT FOUND THEN
    RAISE EXCEPTION 'المشارك غير موجود أو لا يمكن تعديل مالك التحدّي';
  END IF;
END;
$function$;

REVOKE ALL ON FUNCTION public.set_challenge_member_access(uuid, uuid, text, text[])
  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.set_challenge_member_access(uuid, uuid, text, text[])
  TO authenticated;

-- Keep the existing scoring validation trigger as the single source of truth.
-- A client cannot choose the review status or the amount of points.
CREATE OR REPLACE FUNCTION public.validate_completion()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = ''
AS $completion$
DECLARE
  v_fasting boolean;
  v_key text;
  v_points smallint;
  v_active_from date;
  v_active_until date;
  v_review_required boolean;
BEGIN
  IF TG_OP = 'INSERT' THEN
    -- Validate participant identity/date and the challenge goal exactly when
    -- the completion is submitted. Later rule edits must not block review of
    -- a previously valid, frozen submission.
    PERFORM public.validate_user_day(new.challenge_id, new.user_id, new.log_date);

    SELECT
      habit_row.is_fasting,
      habit_row.habit_key,
      habit_row.points,
      habit_row.active_from,
      habit_row.active_until,
      challenge_row.require_completion_review
    INTO
      v_fasting, v_key, v_points, v_active_from, v_active_until, v_review_required
    FROM public.habits AS habit_row
    JOIN public.challenges AS challenge_row
      ON challenge_row.id = habit_row.challenge_id
    WHERE habit_row.id = new.habit_id
      AND habit_row.challenge_id = new.challenge_id;

    IF v_key IS NULL THEN
      RAISE EXCEPTION 'العادة غير مرتبطة بهذا التحدّي';
    END IF;

    IF new.log_date < v_active_from
       OR (v_active_until IS NOT NULL AND new.log_date > v_active_until) THEN
      RAISE EXCEPTION 'هذا الهدف غير متاح في التاريخ المحدد';
    END IF;

    IF v_fasting AND EXTRACT(ISODOW FROM new.log_date) NOT IN (1, 4) THEN
      RAISE EXCEPTION 'هذا الهدف لا يمكن تسجيله إلا يوم الاثنين أو الخميس';
    END IF;

    IF v_key = 'chess' AND new.quantity NOT BETWEEN 1 AND 2 THEN
      RAISE EXCEPTION 'عدد المباريات يجب أن يكون 1 أو 2';
    END IF;
    IF v_key <> 'chess' THEN
      new.quantity := 1;
    END IF;

    new.points_awarded := v_points;
    new.reviewed_by := NULL;
    new.reviewed_at := NULL;
    new.reviewer_note := NULL;

    IF COALESCE(v_review_required, false) THEN
      IF char_length(pg_catalog.btrim(COALESCE(new.evidence_note, ''))) NOT BETWEEN 5 AND 1500 THEN
        RAISE EXCEPTION 'أضف وصف إثبات من 5 إلى 1500 حرف قبل إرسال الإنجاز للمراجعة';
      END IF;
      new.review_status := 'pending';
    ELSE
      new.review_status := 'approved';
    END IF;
  ELSE
    -- Preserve the identity, evidence and historical score. Review status can
    -- move only through the guarded owner/delegate RPC.
    new.challenge_id := old.challenge_id;
    new.user_id := old.user_id;
    new.habit_id := old.habit_id;
    new.log_date := old.log_date;
    new.quantity := old.quantity;
    new.points_awarded := old.points_awarded;
    new.evidence_note := old.evidence_note;

    IF COALESCE(pg_catalog.current_setting('challenge.review_rpc', true), '') = 'on' THEN
      IF old.review_status <> 'pending'
         OR new.review_status NOT IN ('approved', 'rejected')
         OR new.reviewed_by IS DISTINCT FROM (SELECT auth.uid())
         OR new.reviewed_at IS NULL THEN
        RAISE EXCEPTION 'انتقال حالة المراجعة غير صالح';
      END IF;
    ELSE
      new.review_status := old.review_status;
      new.reviewed_by := old.reviewed_by;
      new.reviewed_at := old.reviewed_at;
      new.reviewer_note := old.reviewer_note;
    END IF;
  END IF;

  RETURN new;
END;
$completion$;

-- Challenge owners (implicitly) or explicitly delegated reviewers may configure
-- review policy. Turning it off while a queue exists is prohibited.
CREATE OR REPLACE FUNCTION public.set_challenge_completion_review(
  p_challenge_id uuid,
  p_required boolean
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
  IF (SELECT auth.uid()) IS NULL THEN
    RAISE EXCEPTION 'يجب تسجيل الدخول أولاً';
  END IF;
  IF NOT public.has_challenge_permission(p_challenge_id, 'manage_rules') THEN
    RAISE EXCEPTION 'لا تملك صلاحية تعديل قواعد مراجعة الإنجازات';
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM public.challenges
    WHERE id = p_challenge_id
  ) THEN
    RAISE EXCEPTION 'التحدّي غير موجود';
  END IF;

  IF NOT COALESCE(p_required, false)
     AND EXISTS (
       SELECT 1 FROM public.habit_completions
       WHERE challenge_id = p_challenge_id
         AND review_status = 'pending'
     ) THEN
    RAISE EXCEPTION 'عالج طلبات مراجعة الإنجازات المعلّقة قبل تعطيل المراجعة';
  END IF;

  UPDATE public.challenges
  SET require_completion_review = COALESCE(p_required, false)
  WHERE id = p_challenge_id;
END;
$function$;

REVOKE ALL ON FUNCTION public.set_challenge_completion_review(uuid, boolean)
  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.set_challenge_completion_review(uuid, boolean)
  TO authenticated;

-- Only owners or explicit reviewers can see the restricted review queue.
CREATE OR REPLACE FUNCTION public.get_completion_review_queue(p_challenge_id uuid)
RETURNS TABLE (
  completion_id uuid,
  user_id uuid,
  display_name text,
  goal_name text,
  log_date date,
  evidence_note text,
  points_snapshot integer,
  created_at timestamptz
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
  IF (SELECT auth.uid()) IS NULL THEN
    RAISE EXCEPTION 'يجب تسجيل الدخول أولاً';
  END IF;
  IF NOT public.has_challenge_permission(p_challenge_id, 'review_completions') THEN
    RAISE EXCEPTION 'لا تملك صلاحية مراجعة إثباتات الإنجاز';
  END IF;

  RETURN QUERY
  SELECT
    completion_row.id,
    completion_row.user_id,
    profile_row.display_name,
    habit_row.name,
    completion_row.log_date,
    completion_row.evidence_note,
    completion_row.points_awarded::integer,
    completion_row.created_at
  FROM public.habit_completions AS completion_row
  JOIN public.profiles AS profile_row
    ON profile_row.id = completion_row.user_id
  JOIN public.habits AS habit_row
    ON habit_row.id = completion_row.habit_id
   AND habit_row.challenge_id = completion_row.challenge_id
  WHERE completion_row.challenge_id = p_challenge_id
    AND completion_row.review_status = 'pending'
    AND completion_row.user_id <> (SELECT auth.uid())
  ORDER BY completion_row.created_at ASC;
END;
$function$;

REVOKE ALL ON FUNCTION public.get_completion_review_queue(uuid)
  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_completion_review_queue(uuid)
  TO authenticated;

-- A reviewer must be explicitly empowered; role names and unrelated permissions
-- do not grant review authority. A participant cannot review their own evidence.
CREATE OR REPLACE FUNCTION public.review_habit_completion(
  p_completion_id uuid,
  p_approve boolean,
  p_reviewer_note text DEFAULT ''
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_challenge_id uuid;
  v_completion public.habit_completions%ROWTYPE;
BEGIN
  IF (SELECT auth.uid()) IS NULL THEN
    RAISE EXCEPTION 'يجب تسجيل الدخول أولاً';
  END IF;
  IF p_approve IS NULL THEN
    RAISE EXCEPTION 'قرار المراجعة غير صالح';
  END IF;
  IF char_length(COALESCE(p_reviewer_note, '')) > 500 THEN
    RAISE EXCEPTION 'ملاحظة المراجع أطول من 500 حرف';
  END IF;

  SELECT challenge_id
  INTO v_challenge_id
  FROM public.habit_completions
  WHERE id = p_completion_id;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'طلب الإنجاز غير موجود';
  END IF;

  PERFORM 1
  FROM public.challenges
  WHERE id = v_challenge_id
  FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'التحدّي غير موجود';
  END IF;

  SELECT *
  INTO v_completion
  FROM public.habit_completions
  WHERE id = p_completion_id
  FOR UPDATE;

  IF NOT public.has_challenge_permission(v_challenge_id, 'review_completions') THEN
    RAISE EXCEPTION 'لا تملك صلاحية مراجعة إثباتات الإنجاز';
  END IF;
  IF v_completion.user_id = (SELECT auth.uid()) THEN
    RAISE EXCEPTION 'لا يمكنك مراجعة إثبات الإنجاز الخاص بك';
  END IF;
  IF v_completion.review_status <> 'pending' THEN
    RAISE EXCEPTION 'تمت مراجعة هذا الإنجاز بالفعل';
  END IF;

  PERFORM pg_catalog.set_config('challenge.review_rpc', 'on', true);

  UPDATE public.habit_completions
  SET review_status = CASE WHEN p_approve THEN 'approved' ELSE 'rejected' END,
      reviewed_by = (SELECT auth.uid()),
      reviewed_at = pg_catalog.now(),
      reviewer_note = NULLIF(pg_catalog.btrim(COALESCE(p_reviewer_note, '')), '')
  WHERE id = p_completion_id;

  PERFORM pg_catalog.set_config('challenge.review_rpc', 'off', true);
END;
$function$;

REVOKE ALL ON FUNCTION public.review_habit_completion(uuid, boolean, text)
  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.review_habit_completion(uuid, boolean, text)
  TO authenticated;

-- Pending/rejected completions do not count as progress, streaks, achievements,
-- points or peer analytics. Old rows default to approved and remain unchanged.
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
  WHERE completion_row.user_id = p_user_id
    AND completion_row.review_status = 'approved';

  SELECT COALESCE(SUM(reading_row.pages_read), 0)::integer
  INTO v_pages
  FROM public.reading_logs AS reading_row
  WHERE reading_row.user_id = p_user_id;

  WITH days AS (
    SELECT DISTINCT completion_row.log_date
    FROM public.habit_completions AS completion_row
    WHERE completion_row.user_id = p_user_id
      AND completion_row.review_status = 'approved'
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
      AND completion_row.review_status = 'approved'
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
      AND completion_row.review_status = 'approved'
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

-- D-082 leaderboard projection, with only approved completions counted.
CREATE OR REPLACE FUNCTION public.get_challenge_leaderboard(p_challenge_id uuid)
RETURNS TABLE(
  user_id uuid,
  display_name text,
  avatar_url text,
  points integer,
  possible_points integer,
  adherence_pct numeric,
  full_days integer,
  habits_done integer,
  pages_read integer,
  best_streak integer
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $leaderboard$
#variable_conflict use_column
DECLARE
  v_start date;
  v_end date;
  v_today date;
  v_user_id uuid := (SELECT auth.uid());
  v_can_view_analytics boolean := false;
BEGIN
  IF NOT public.is_challenge_member(p_challenge_id) THEN
    RAISE EXCEPTION 'ليس لديك صلاحية الوصول إلى هذا التحدّي';
  END IF;

  v_can_view_analytics := public.has_challenge_permission(
    p_challenge_id, 'view_analytics'
  );
  SELECT start_date, end_date
  INTO v_start, v_end
  FROM public.challenges
  WHERE id = p_challenge_id;
  IF v_start IS NULL THEN
    RAISE EXCEPTION 'التحدّي غير موجود';
  END IF;
  v_today := LEAST(v_end, (pg_catalog.now() AT TIME ZONE 'Africa/Algiers')::date);
  IF v_today < v_start THEN
    v_today := v_start - 1;
  END IF;

  RETURN QUERY
  WITH calendar AS (
    SELECT series_day.day_date::date AS day_date
    FROM pg_catalog.generate_series(
      v_start::timestamp,
      v_today::timestamp,
      interval '1 day'
    ) AS series_day(day_date)
    WHERE v_today >= v_start
  ),
  member_days AS (
    SELECT
      member_row.user_id,
      calendar_row.day_date,
      COALESCE(SUM(goal_row.points) FILTER (WHERE goal_row.id IS NOT NULL), 0)::integer AS expected_points,
      COALESCE(SUM(completion_row.points_awarded) FILTER (WHERE completion_row.habit_id IS NOT NULL), 0)::integer AS day_points,
      COUNT(completion_row.habit_id)::integer AS day_completions,
      COUNT(goal_row.id) FILTER (WHERE goal_row.is_required)::integer AS required_total,
      COUNT(completion_row.habit_id) FILTER (WHERE goal_row.is_required)::integer AS required_done
    FROM public.challenge_members AS member_row
    CROSS JOIN calendar AS calendar_row
    LEFT JOIN public.habits AS goal_row
      ON goal_row.challenge_id = p_challenge_id
      AND calendar_row.day_date >= goal_row.active_from
      AND (goal_row.active_until IS NULL OR calendar_row.day_date <= goal_row.active_until)
      AND (NOT goal_row.is_fasting OR EXTRACT(ISODOW FROM calendar_row.day_date) IN (1, 4))
    LEFT JOIN public.habit_completions AS completion_row
      ON completion_row.challenge_id = p_challenge_id
      AND completion_row.user_id = member_row.user_id
      AND completion_row.habit_id = goal_row.id
      AND completion_row.log_date = calendar_row.day_date
      AND completion_row.review_status = 'approved'
    WHERE member_row.challenge_id = p_challenge_id
    GROUP BY member_row.user_id, calendar_row.day_date
  ),
  streak_days AS (
    SELECT
      member_day.user_id,
      member_day.day_date,
      member_day.day_date - (ROW_NUMBER() OVER (
        PARTITION BY member_day.user_id ORDER BY member_day.day_date
      ))::integer AS group_key
    FROM member_days AS member_day
    WHERE member_day.required_total > 0
      AND member_day.required_done = member_day.required_total
  ),
  streaks AS (
    SELECT
      streak_row.user_id,
      MAX(streak_row.streak_count)::integer AS best_streak
    FROM (
      SELECT
        streak_day.user_id,
        streak_day.group_key,
        COUNT(*)::integer AS streak_count
      FROM streak_days AS streak_day
      GROUP BY streak_day.user_id, streak_day.group_key
    ) AS streak_row
    GROUP BY streak_row.user_id
  ),
  totals AS (
    SELECT
      member_row.user_id,
      COALESCE(SUM(day_row.day_points), 0)::integer AS points,
      COALESCE(SUM(day_row.expected_points), 0)::integer AS possible_points,
      COALESCE(COUNT(*) FILTER (
        WHERE day_row.required_total > 0
          AND day_row.required_done = day_row.required_total
      ), 0)::integer AS full_days,
      COALESCE(SUM(day_row.day_completions), 0)::integer AS habits_done
    FROM public.challenge_members AS member_row
    LEFT JOIN member_days AS day_row
      ON day_row.user_id = member_row.user_id
    WHERE member_row.challenge_id = p_challenge_id
    GROUP BY member_row.user_id
  ),
  reading AS (
    SELECT
      reading_row.user_id,
      SUM(reading_row.pages_read)::integer AS pages
    FROM public.reading_logs AS reading_row
    WHERE reading_row.challenge_id = p_challenge_id
      AND reading_row.log_date BETWEEN v_start AND v_today
    GROUP BY reading_row.user_id
  )
  SELECT
    total_row.user_id,
    profile_row.display_name,
    profile_row.avatar_url,
    total_row.points,
    CASE
      WHEN v_can_view_analytics OR total_row.user_id = v_user_id
      THEN total_row.possible_points
      ELSE NULL::integer
    END,
    CASE
      WHEN v_can_view_analytics OR total_row.user_id = v_user_id
      THEN CASE
        WHEN total_row.possible_points = 0 THEN 0
        ELSE ROUND(total_row.points::numeric / total_row.possible_points * 100, 1)
      END
      ELSE NULL::numeric
    END,
    CASE
      WHEN v_can_view_analytics OR total_row.user_id = v_user_id
      THEN total_row.full_days
      ELSE NULL::integer
    END,
    CASE
      WHEN v_can_view_analytics OR total_row.user_id = v_user_id
      THEN total_row.habits_done
      ELSE NULL::integer
    END,
    CASE
      WHEN v_can_view_analytics OR total_row.user_id = v_user_id
      THEN COALESCE(reading_row.pages, 0)
      ELSE NULL::integer
    END,
    CASE
      WHEN v_can_view_analytics OR total_row.user_id = v_user_id
      THEN COALESCE(streak_row.best_streak, 0)
      ELSE NULL::integer
    END
  FROM totals AS total_row
  JOIN public.profiles AS profile_row
    ON profile_row.id = total_row.user_id
  LEFT JOIN reading AS reading_row
    ON reading_row.user_id = total_row.user_id
  LEFT JOIN streaks AS streak_row
    ON streak_row.user_id = total_row.user_id
  ORDER BY total_row.points DESC, profile_row.display_name;
END;
$leaderboard$;

REVOKE ALL ON FUNCTION public.get_challenge_leaderboard(uuid)
  FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.get_challenge_leaderboard(uuid)
  TO authenticated;
