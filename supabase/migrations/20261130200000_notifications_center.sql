-- D-028: in-app notification center with per-category preferences.
-- Push delivery is intentionally out of scope; notifications are stored and
-- read from the authenticated application only.

CREATE TABLE public.notification_preferences (
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  preference_key text NOT NULL CHECK (preference_key IN (
    'challenge_invites',
    'join_requests',
    'comments',
    'achievements',
    'level_ups',
    'challenge_updates',
    'review_decisions',
    'competition_activity',
    'social_activity'
  )),
  enabled boolean NOT NULL,
  updated_at timestamptz NOT NULL DEFAULT pg_catalog.now(),
  PRIMARY KEY (user_id, preference_key)
);

CREATE TABLE public.user_notifications (
  id uuid PRIMARY KEY DEFAULT extensions.gen_random_uuid(),
  recipient_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  notification_type text NOT NULL CHECK (notification_type IN (
    'join_request',
    'join_result',
    'comment',
    'achievement',
    'challenge_extended',
    'challenge_completed',
    'review_decision',
    'competition_award',
    'friend_request',
    'friend_request_result'
  )),
  actor_id uuid REFERENCES auth.users(id) ON DELETE SET NULL,
  actor_display_name text,
  challenge_id uuid REFERENCES public.challenges(id) ON DELETE CASCADE,
  entity_type text,
  entity_id uuid,
  title text NOT NULL CHECK (char_length(title) BETWEEN 1 AND 120),
  body text NOT NULL CHECK (char_length(body) BETWEEN 1 AND 500),
  dedupe_key text NOT NULL CHECK (char_length(dedupe_key) BETWEEN 1 AND 200),
  is_read boolean NOT NULL DEFAULT false,
  created_at timestamptz NOT NULL DEFAULT pg_catalog.now(),
  read_at timestamptz,
  CONSTRAINT user_notifications_read_state_check CHECK (
    (is_read AND read_at IS NOT NULL)
    OR (NOT is_read AND read_at IS NULL)
  ),
  CONSTRAINT user_notifications_no_self_actor_check CHECK (
    actor_id IS NULL OR actor_id <> recipient_id
  ),
  CONSTRAINT user_notifications_recipient_dedupe_key UNIQUE (recipient_id, dedupe_key)
);

CREATE INDEX user_notifications_recipient_created_idx
  ON public.user_notifications (recipient_id, created_at DESC, id DESC);
CREATE INDEX user_notifications_unread_idx
  ON public.user_notifications (recipient_id, created_at DESC)
  WHERE NOT is_read;

ALTER TABLE public.notification_preferences ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.user_notifications ENABLE ROW LEVEL SECURITY;

REVOKE ALL PRIVILEGES ON TABLE
  public.notification_preferences,
  public.user_notifications
  FROM PUBLIC, anon, authenticated;

CREATE POLICY notification_preferences_select_own
  ON public.notification_preferences
  FOR SELECT TO authenticated
  USING (user_id = (SELECT auth.uid()));

COMMENT ON TABLE public.notification_preferences IS
  'Private per-user controls for in-app notification categories. Push delivery is not included.';
COMMENT ON TABLE public.user_notifications IS
  'Private in-app notification feed. Rows are created only by trusted database events and read/updated through scoped RPCs.';

-- Defaults intentionally keep engagement noise low.
CREATE OR REPLACE FUNCTION public.seed_notification_preferences()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
  INSERT INTO public.notification_preferences (user_id, preference_key, enabled)
  VALUES
    (NEW.id, 'challenge_invites', true),
    (NEW.id, 'join_requests', true),
    (NEW.id, 'comments', false),
    (NEW.id, 'achievements', false),
    (NEW.id, 'level_ups', false),
    (NEW.id, 'challenge_updates', true),
    (NEW.id, 'review_decisions', true),
    (NEW.id, 'competition_activity', false),
    (NEW.id, 'social_activity', true)
  ON CONFLICT (user_id, preference_key) DO NOTHING;
  RETURN NEW;
END;
$function$;

REVOKE ALL ON FUNCTION public.seed_notification_preferences()
  FROM PUBLIC, anon, authenticated;

CREATE TRIGGER profiles_seed_notification_preferences
  AFTER INSERT ON public.profiles
  FOR EACH ROW
  EXECUTE FUNCTION public.seed_notification_preferences();

-- Backfill preferences for accounts that existed before this migration.
INSERT INTO public.notification_preferences (user_id, preference_key, enabled)
SELECT
  profile_row.id,
  preference_row.preference_key,
  preference_row.enabled
FROM public.profiles AS profile_row
CROSS JOIN (
  VALUES
    ('challenge_invites', true),
    ('join_requests', true),
    ('comments', false),
    ('achievements', false),
    ('level_ups', false),
    ('challenge_updates', true),
    ('review_decisions', true),
    ('competition_activity', false),
    ('social_activity', true)
) AS preference_row(preference_key, enabled)
ON CONFLICT (user_id, preference_key) DO NOTHING;

CREATE OR REPLACE FUNCTION public.notification_preference_is_enabled(
  p_user_id uuid,
  p_preference_key text
)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT COALESCE(
    (
      SELECT preference_row.enabled
      FROM public.notification_preferences AS preference_row
      WHERE preference_row.user_id = p_user_id
        AND preference_row.preference_key = p_preference_key
    ),
    CASE p_preference_key
      WHEN 'challenge_invites' THEN true
      WHEN 'join_requests' THEN true
      WHEN 'challenge_updates' THEN true
      WHEN 'review_decisions' THEN true
      WHEN 'social_activity' THEN true
      ELSE false
    END
  );
$function$;

REVOKE ALL ON FUNCTION public.notification_preference_is_enabled(uuid, text)
  FROM PUBLIC, anon, authenticated;

-- Internal writer: all notification content and recipients originate from
-- trusted database events, never from browser-supplied recipient IDs or points.
CREATE OR REPLACE FUNCTION public.create_user_notification(
  p_recipient_id uuid,
  p_notification_type text,
  p_preference_key text,
  p_actor_id uuid,
  p_challenge_id uuid,
  p_entity_type text,
  p_entity_id uuid,
  p_title text,
  p_body text,
  p_dedupe_key text
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_actor_display_name text;
BEGIN
  IF p_recipient_id IS NULL
     OR p_recipient_id = p_actor_id
     OR NOT public.notification_preference_is_enabled(p_recipient_id, p_preference_key) THEN
    RETURN;
  END IF;

  IF p_preference_key NOT IN (
    'challenge_invites', 'join_requests', 'comments', 'achievements',
    'level_ups', 'challenge_updates', 'review_decisions',
    'competition_activity', 'social_activity'
  ) THEN
    RAISE EXCEPTION 'نوع تفضيل الإشعار غير صالح';
  END IF;

  IF p_actor_id IS NOT NULL THEN
    SELECT NULLIF(pg_catalog.btrim(profile_row.display_name), '')
    INTO v_actor_display_name
    FROM public.profiles AS profile_row
    WHERE profile_row.id = p_actor_id;
  END IF;

  INSERT INTO public.user_notifications (
    recipient_id, notification_type, actor_id, actor_display_name,
    challenge_id, entity_type, entity_id, title, body, dedupe_key
  )
  VALUES (
    p_recipient_id, p_notification_type, p_actor_id, v_actor_display_name,
    p_challenge_id, p_entity_type, p_entity_id, p_title, p_body, p_dedupe_key
  )
  ON CONFLICT (recipient_id, dedupe_key) DO NOTHING;
END;
$function$;

REVOKE ALL ON FUNCTION public.create_user_notification(
  uuid, text, text, uuid, uuid, text, uuid, text, text, text
) FROM PUBLIC, anon, authenticated;

-- Incoming join requests go to the owner and explicitly delegated request managers.
-- The requester receives a separate result notification when the decision is made.
CREATE OR REPLACE FUNCTION public.notify_join_request_event()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_challenge_title text;
  v_recipient_id uuid;
BEGIN
  IF TG_OP = 'INSERT'
     OR (TG_OP = 'UPDATE' AND OLD.status <> 'pending' AND NEW.status = 'pending') THEN
    SELECT challenge_row.title
    INTO v_challenge_title
    FROM public.challenges AS challenge_row
    WHERE challenge_row.id = NEW.challenge_id;

    FOR v_recipient_id IN
      SELECT challenge_row.owner_user_id
      FROM public.challenges AS challenge_row
      WHERE challenge_row.id = NEW.challenge_id
      UNION
      SELECT member_row.user_id
      FROM public.challenge_members AS member_row
      WHERE member_row.challenge_id = NEW.challenge_id
        AND 'manage_join_requests' = ANY(COALESCE(member_row.permissions, ARRAY[]::text[]))
    LOOP
      PERFORM public.create_user_notification(
        v_recipient_id, 'join_request', 'join_requests',
        NEW.user_id, NEW.challenge_id, 'join_request', NEW.id,
        'طلب انضمام جديد',
        'وصل طلب جديد للانضمام إلى «' || COALESCE(v_challenge_title, 'التحدّي') || '».',
        'join-request:' || NEW.id::text
      );
    END LOOP;

  ELSIF TG_OP = 'UPDATE'
    AND OLD.status = 'pending'
    AND NEW.status IN ('approved', 'rejected') THEN
    SELECT challenge_row.title
    INTO v_challenge_title
    FROM public.challenges AS challenge_row
    WHERE challenge_row.id = NEW.challenge_id;

    PERFORM public.create_user_notification(
      NEW.user_id, 'join_result', 'join_requests',
      NEW.reviewed_by, NEW.challenge_id, 'join_request', NEW.id,
      CASE WHEN NEW.status = 'approved' THEN 'تم قبول طلب الانضمام' ELSE 'لم تتم الموافقة على طلب الانضمام' END,
      CASE
        WHEN NEW.status = 'approved'
          THEN 'تم قبول طلبك للانضمام إلى «' || COALESCE(v_challenge_title, 'التحدّي') || '».'
        ELSE 'تم رفض طلبك للانضمام إلى «' || COALESCE(v_challenge_title, 'التحدّي') || '».'
      END,
      'join-result:' || NEW.id::text || ':' || NEW.status
    );
  END IF;

  RETURN NEW;
END;
$function$;

REVOKE ALL ON FUNCTION public.notify_join_request_event()
  FROM PUBLIC, anon, authenticated;

CREATE TRIGGER challenge_join_requests_notify_insert
  AFTER INSERT ON public.challenge_join_requests
  FOR EACH ROW
  EXECUTE FUNCTION public.notify_join_request_event();

CREATE TRIGGER challenge_join_requests_notify_decision
  AFTER UPDATE OF status ON public.challenge_join_requests
  FOR EACH ROW
  EXECUTE FUNCTION public.notify_join_request_event();

-- Notify the author and previous participants in the same comment thread.
CREATE OR REPLACE FUNCTION public.notify_comment_event()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_challenge_title text;
  v_recipient_id uuid;
BEGIN
  SELECT challenge_row.title
  INTO v_challenge_title
  FROM public.challenges AS challenge_row
  WHERE challenge_row.id = NEW.challenge_id;

  FOR v_recipient_id IN
    SELECT recipient_row.user_id
    FROM (
      SELECT post_row.author_id AS user_id
      FROM public.challenge_posts AS post_row
      WHERE post_row.id = NEW.post_id
      UNION
      SELECT comment_row.author_id AS user_id
      FROM public.challenge_comments AS comment_row
      WHERE comment_row.post_id = NEW.post_id
        AND comment_row.id <> NEW.id
    ) AS recipient_row
    WHERE recipient_row.user_id <> NEW.author_id
  LOOP
    PERFORM public.create_user_notification(
      v_recipient_id, 'comment', 'comments',
      NEW.author_id, NEW.challenge_id, 'comment', NEW.id,
      'تعليق جديد',
      'هناك تعليق جديد على منشور تشارك فيه ضمن «' || COALESCE(v_challenge_title, 'التحدّي') || '».',
      'comment:' || NEW.id::text
    );
  END LOOP;

  RETURN NEW;
END;
$function$;

REVOKE ALL ON FUNCTION public.notify_comment_event()
  FROM PUBLIC, anon, authenticated;

CREATE TRIGGER challenge_comments_notify_insert
  AFTER INSERT ON public.challenge_comments
  FOR EACH ROW
  EXECUTE FUNCTION public.notify_comment_event();

-- Friend requests and their decisions are distinct social events.
CREATE OR REPLACE FUNCTION public.notify_friend_request_event()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
  IF TG_OP = 'INSERT' AND NEW.status = 'pending' THEN
    PERFORM public.create_user_notification(
      NEW.recipient_id, 'friend_request', 'social_activity',
      NEW.requester_id, NULL, 'friend_request', NEW.id,
      'طلب صداقة جديد',
      'أرسل لك أحد المستخدمين طلب صداقة.',
      'friend-request:' || NEW.id::text
    );
  ELSIF TG_OP = 'UPDATE'
    AND OLD.status = 'pending'
    AND NEW.status IN ('accepted', 'declined') THEN
    PERFORM public.create_user_notification(
      NEW.requester_id, 'friend_request_result', 'social_activity',
      NEW.recipient_id, NULL, 'friend_request', NEW.id,
      CASE WHEN NEW.status = 'accepted' THEN 'تم قبول طلب الصداقة' ELSE 'لم تتم الموافقة على طلب الصداقة' END,
      CASE
        WHEN NEW.status = 'accepted' THEN 'تم قبول طلب الصداقة الذي أرسلته.'
        ELSE 'لم تتم الموافقة على طلب الصداقة الذي أرسلته.'
      END,
      'friend-request-result:' || NEW.id::text || ':' || NEW.status
    );
  END IF;
  RETURN NEW;
END;
$function$;

REVOKE ALL ON FUNCTION public.notify_friend_request_event()
  FROM PUBLIC, anon, authenticated;

CREATE TRIGGER user_friend_requests_notify_insert
  AFTER INSERT ON public.user_friend_requests
  FOR EACH ROW
  EXECUTE FUNCTION public.notify_friend_request_event();

CREATE TRIGGER user_friend_requests_notify_decision
  AFTER UPDATE OF status ON public.user_friend_requests
  FOR EACH ROW
  EXECUTE FUNCTION public.notify_friend_request_event();

-- Badge notifications are optional by default to avoid turning achievements
-- into a noisy feed. Unapproved XP/level thresholds do not generate events.
CREATE OR REPLACE FUNCTION public.notify_achievement_event()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_label text;
BEGIN
  v_label := CASE NEW.achievement_key
    WHEN 'first_step' THEN 'الخطوة الأولى'
    WHEN 'streak_7' THEN 'سلسلة 7 أيام'
    WHEN 'streak_30' THEN 'سلسلة 30 يوماً'
    WHEN 'tasks_100' THEN '100 إنجاز'
    WHEN 'pages_100' THEN '100 صفحة قراءة'
    ELSE NEW.achievement_key
  END;

  PERFORM public.create_user_notification(
    NEW.user_id, 'achievement', 'achievements',
    NULL, NULL, 'achievement', NULL,
    'إنجاز جديد',
    'حصلت على شارة «' || v_label || '».',
    'achievement:' || NEW.achievement_key
  );
  RETURN NEW;
END;
$function$;

REVOKE ALL ON FUNCTION public.notify_achievement_event()
  FROM PUBLIC, anon, authenticated;

CREATE TRIGGER user_achievements_notify_insert
  AFTER INSERT ON public.user_achievements
  FOR EACH ROW
  EXECUTE FUNCTION public.notify_achievement_event();

-- Challenge extensions and completion announcements are sent only to current
-- members. The triggering manager does not receive a notification about their own action.
CREATE OR REPLACE FUNCTION public.notify_challenge_update_event()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_recipient_id uuid;
BEGIN
  IF NEW.end_date > OLD.end_date THEN
    FOR v_recipient_id IN
      SELECT member_row.user_id
      FROM public.challenge_members AS member_row
      WHERE member_row.challenge_id = NEW.id
    LOOP
      PERFORM public.create_user_notification(
        v_recipient_id, 'challenge_extended', 'challenge_updates',
        (SELECT auth.uid()), NEW.id, 'challenge', NEW.id,
        'تمديد موعد التحدّي',
        'تم تمديد موعد «' || NEW.title || '» إلى ' || pg_catalog.to_char(NEW.end_date, 'YYYY-MM-DD') || '.',
        'challenge-extension:' || NEW.id::text || ':' || NEW.end_date::text
      );
    END LOOP;
  END IF;

  IF OLD.status IS DISTINCT FROM NEW.status AND NEW.status = 'completed' THEN
    FOR v_recipient_id IN
      SELECT member_row.user_id
      FROM public.challenge_members AS member_row
      WHERE member_row.challenge_id = NEW.id
    LOOP
      PERFORM public.create_user_notification(
        v_recipient_id, 'challenge_completed', 'challenge_updates',
        (SELECT auth.uid()), NEW.id, 'challenge', NEW.id,
        'اكتمل التحدّي',
        'تم إنهاء التحدّي «' || NEW.title || '» واعتماد نتائجه.',
        'challenge-completed:' || NEW.id::text
      );
    END LOOP;
  END IF;

  RETURN NEW;
END;
$function$;

REVOKE ALL ON FUNCTION public.notify_challenge_update_event()
  FROM PUBLIC, anon, authenticated;

CREATE TRIGGER challenges_notify_updates
  AFTER UPDATE OF end_date, status ON public.challenges
  FOR EACH ROW
  EXECUTE FUNCTION public.notify_challenge_update_event();

-- A review decision is visible only to the participant who submitted the proof.
CREATE OR REPLACE FUNCTION public.notify_completion_review_event()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_challenge_title text;
  v_goal_name text;
BEGIN
  IF OLD.review_status = 'pending'
     AND NEW.review_status IN ('approved', 'rejected') THEN
    SELECT challenge_row.title, habit_row.name
    INTO v_challenge_title, v_goal_name
    FROM public.challenges AS challenge_row
    JOIN public.habits AS habit_row
      ON habit_row.id = NEW.habit_id
     AND habit_row.challenge_id = NEW.challenge_id
    WHERE challenge_row.id = NEW.challenge_id;

    PERFORM public.create_user_notification(
      NEW.user_id, 'review_decision', 'review_decisions',
      NEW.reviewed_by, NEW.challenge_id, 'completion', NEW.id,
      'قرار بشأن إثبات الإنجاز',
      CASE
        WHEN NEW.review_status = 'approved'
          THEN 'تم اعتماد إنجاز «' || COALESCE(v_goal_name, 'الهدف') || '» في «' || COALESCE(v_challenge_title, 'التحدّي') || '»، واحتُسبت نقاطه.'
        ELSE 'رُفض إثبات إنجاز «' || COALESCE(v_goal_name, 'الهدف') || '» في «' || COALESCE(v_challenge_title, 'التحدّي') || '»، ولم تُحتسب نقاطه.'
      END,
      'review-decision:' || NEW.id::text || ':' || NEW.review_status
    );
  END IF;
  RETURN NEW;
END;
$function$;

REVOKE ALL ON FUNCTION public.notify_completion_review_event()
  FROM PUBLIC, anon, authenticated;

CREATE TRIGGER habit_completions_notify_review_decision
  AFTER UPDATE OF review_status ON public.habit_completions
  FOR EACH ROW
  EXECUTE FUNCTION public.notify_completion_review_event();

-- Podium notifications go only to the participant receiving the award.
CREATE OR REPLACE FUNCTION public.notify_competition_award_event()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_challenge_title text;
  v_place_label text;
BEGIN
  SELECT challenge_row.title
  INTO v_challenge_title
  FROM public.challenges AS challenge_row
  WHERE challenge_row.id = NEW.challenge_id;

  v_place_label := CASE NEW.place
    WHEN 1 THEN 'المركز الأول'
    WHEN 2 THEN 'المركز الثاني'
    WHEN 3 THEN 'المركز الثالث'
    ELSE 'المركز ' || NEW.place::text
  END;

  PERFORM public.create_user_notification(
    NEW.user_id, 'competition_award', 'competition_activity',
    NULL, NEW.challenge_id, 'challenge_award', NEW.challenge_id,
    'نتيجة المنافسة',
    'حققت ' || v_place_label || ' في تحدّي «' || COALESCE(v_challenge_title, 'التحدّي') || '».',
    'competition-award:' || NEW.challenge_id::text || ':' || NEW.user_id::text
  );
  RETURN NEW;
END;
$function$;

REVOKE ALL ON FUNCTION public.notify_competition_award_event()
  FROM PUBLIC, anon, authenticated;

CREATE TRIGGER challenge_awards_notify_insert
  AFTER INSERT ON public.challenge_awards
  FOR EACH ROW
  EXECUTE FUNCTION public.notify_competition_award_event();

-- Authenticated users interact with their own feed through narrowly scoped RPCs.
CREATE OR REPLACE FUNCTION public.get_my_notifications(p_limit integer DEFAULT 40)
RETURNS TABLE (
  id uuid,
  notification_type text,
  actor_id uuid,
  actor_display_name text,
  challenge_id uuid,
  challenge_title text,
  entity_type text,
  entity_id uuid,
  title text,
  body text,
  is_read boolean,
  created_at timestamptz,
  read_at timestamptz
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_user_id uuid := (SELECT auth.uid());
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'يجب تسجيل الدخول أولاً';
  END IF;

  RETURN QUERY
  SELECT
    notification_row.id,
    notification_row.notification_type,
    notification_row.actor_id,
    notification_row.actor_display_name,
    notification_row.challenge_id,
    challenge_row.title,
    notification_row.entity_type,
    notification_row.entity_id,
    notification_row.title,
    notification_row.body,
    notification_row.is_read,
    notification_row.created_at,
    notification_row.read_at
  FROM public.user_notifications AS notification_row
  LEFT JOIN public.challenges AS challenge_row
    ON challenge_row.id = notification_row.challenge_id
  WHERE notification_row.recipient_id = v_user_id
  ORDER BY notification_row.created_at DESC, notification_row.id DESC
  LIMIT LEAST(GREATEST(COALESCE(p_limit, 40), 1), 50);
END;
$function$;

CREATE OR REPLACE FUNCTION public.get_unread_notification_count()
RETURNS integer
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT COUNT(*)::integer
  FROM public.user_notifications AS notification_row
  WHERE notification_row.recipient_id = (SELECT auth.uid())
    AND NOT notification_row.is_read;
$function$;

CREATE OR REPLACE FUNCTION public.mark_notification_read(p_notification_id uuid)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_user_id uuid := (SELECT auth.uid());
  v_rows integer;
BEGIN
  IF v_user_id IS NULL OR p_notification_id IS NULL THEN
    RETURN false;
  END IF;

  UPDATE public.user_notifications AS notification_row
  SET is_read = true, read_at = pg_catalog.now()
  WHERE notification_row.id = p_notification_id
    AND notification_row.recipient_id = v_user_id
    AND NOT notification_row.is_read;

  GET DIAGNOSTICS v_rows = ROW_COUNT;
  RETURN v_rows = 1;
END;
$function$;

CREATE OR REPLACE FUNCTION public.mark_all_notifications_read()
RETURNS integer
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_user_id uuid := (SELECT auth.uid());
  v_rows integer;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'يجب تسجيل الدخول أولاً';
  END IF;

  UPDATE public.user_notifications AS notification_row
  SET is_read = true, read_at = pg_catalog.now()
  WHERE notification_row.recipient_id = v_user_id
    AND NOT notification_row.is_read;

  GET DIAGNOSTICS v_rows = ROW_COUNT;
  RETURN v_rows;
END;
$function$;

CREATE OR REPLACE FUNCTION public.get_my_notification_preferences()
RETURNS TABLE (preference_key text, enabled boolean)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT
    preference_row.preference_key,
    COALESCE(saved_row.enabled, preference_row.default_enabled)
  FROM (
    VALUES
      ('challenge_invites', true),
      ('join_requests', true),
      ('comments', false),
      ('achievements', false),
      ('level_ups', false),
      ('challenge_updates', true),
      ('review_decisions', true),
      ('competition_activity', false),
      ('social_activity', true)
  ) AS preference_row(preference_key, default_enabled)
  LEFT JOIN public.notification_preferences AS saved_row
    ON saved_row.user_id = (SELECT auth.uid())
   AND saved_row.preference_key = preference_row.preference_key
  ORDER BY preference_row.preference_key;
$function$;

CREATE OR REPLACE FUNCTION public.set_notification_preference(
  p_preference_key text,
  p_enabled boolean
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_user_id uuid := (SELECT auth.uid());
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'يجب تسجيل الدخول أولاً';
  END IF;
  IF p_enabled IS NULL OR p_preference_key NOT IN (
    'challenge_invites', 'join_requests', 'comments', 'achievements',
    'level_ups', 'challenge_updates', 'review_decisions',
    'competition_activity', 'social_activity'
  ) THEN
    RAISE EXCEPTION 'إعداد الإشعار غير صالح';
  END IF;

  INSERT INTO public.notification_preferences (user_id, preference_key, enabled, updated_at)
  VALUES (v_user_id, p_preference_key, p_enabled, pg_catalog.now())
  ON CONFLICT (user_id, preference_key)
  DO UPDATE SET enabled = EXCLUDED.enabled, updated_at = EXCLUDED.updated_at;
END;
$function$;

REVOKE ALL ON FUNCTION public.get_my_notifications(integer)
  FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.get_unread_notification_count()
  FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.mark_notification_read(uuid)
  FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.mark_all_notifications_read()
  FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.get_my_notification_preferences()
  FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.set_notification_preference(text, boolean)
  FROM PUBLIC, anon, authenticated;

GRANT EXECUTE ON FUNCTION public.get_my_notifications(integer) TO authenticated;
GRANT EXECUTE ON FUNCTION public.get_unread_notification_count() TO authenticated;
GRANT EXECUTE ON FUNCTION public.mark_notification_read(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.mark_all_notifications_read() TO authenticated;
GRANT EXECUTE ON FUNCTION public.get_my_notification_preferences() TO authenticated;
GRANT EXECUTE ON FUNCTION public.set_notification_preference(text, boolean) TO authenticated;
