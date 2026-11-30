-- D- community: one-level replies and a lightweight post-like interaction.
-- Reaction rows are private to the RPC layer; clients receive only aggregate counts.

ALTER TABLE public.challenge_comments
  ADD COLUMN IF NOT EXISTS parent_comment_id uuid
  REFERENCES public.challenge_comments(id) ON DELETE CASCADE;

CREATE INDEX IF NOT EXISTS idx_challenge_comments_parent
  ON public.challenge_comments(parent_comment_id, created_at ASC)
  WHERE parent_comment_id IS NOT NULL;

COMMENT ON COLUMN public.challenge_comments.parent_comment_id IS
  'Optional direct parent for a one-level reply within the same post and challenge.';

CREATE OR REPLACE FUNCTION public.validate_challenge_comment_parent()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
  IF NEW.parent_comment_id IS NOT NULL AND NOT EXISTS (
    SELECT 1
    FROM public.challenge_comments AS parent_row
    WHERE parent_row.id = NEW.parent_comment_id
      AND parent_row.post_id = NEW.post_id
      AND parent_row.challenge_id = NEW.challenge_id
      AND parent_row.parent_comment_id IS NULL
  ) THEN
    RAISE EXCEPTION 'يجب أن يكون الرد على تعليق رئيسي في المنشور والتحدّي نفسيهما';
  END IF;

  RETURN NEW;
END;
$function$;

REVOKE ALL ON FUNCTION public.validate_challenge_comment_parent()
  FROM PUBLIC, anon, authenticated;

DROP TRIGGER IF EXISTS challenge_comments_validate_parent
  ON public.challenge_comments;

CREATE TRIGGER challenge_comments_validate_parent
  BEFORE INSERT OR UPDATE OF parent_comment_id, post_id, challenge_id
  ON public.challenge_comments
  FOR EACH ROW
  EXECUTE FUNCTION public.validate_challenge_comment_parent();

CREATE TABLE IF NOT EXISTS public.challenge_post_reactions (
  post_id uuid NOT NULL REFERENCES public.challenge_posts(id) ON DELETE CASCADE,
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  created_at timestamptz NOT NULL DEFAULT pg_catalog.now(),
  PRIMARY KEY (post_id, user_id)
);

CREATE INDEX IF NOT EXISTS idx_challenge_post_reactions_user
  ON public.challenge_post_reactions(user_id, created_at DESC);

ALTER TABLE public.challenge_post_reactions ENABLE ROW LEVEL SECURITY;
REVOKE ALL PRIVILEGES ON TABLE public.challenge_post_reactions
  FROM PUBLIC, anon, authenticated;

COMMENT ON TABLE public.challenge_post_reactions IS
  'One like per participant and post. Browser access is restricted to aggregate and toggle RPCs.';

CREATE OR REPLACE FUNCTION public.get_challenge_post_reaction_summary(
  p_challenge_id uuid,
  p_post_ids uuid[]
)
RETURNS TABLE (
  post_id uuid,
  reaction_count integer,
  reacted_by_me boolean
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
  IF NOT public.is_challenge_member(p_challenge_id) THEN
    RAISE EXCEPTION 'لا تملك صلاحية عرض تفاعلات هذا التحدّي';
  END IF;
  IF COALESCE(pg_catalog.cardinality(p_post_ids), 0) > 50 THEN
    RAISE EXCEPTION 'يمكن طلب ملخص 50 منشوراً كحد أقصى';
  END IF;

  RETURN QUERY
  SELECT
    post_row.id,
    pg_catalog.count(reaction_row.user_id)::integer,
    COALESCE(pg_catalog.bool_or(reaction_row.user_id = v_user_id), false)
  FROM public.challenge_posts AS post_row
  LEFT JOIN public.challenge_post_reactions AS reaction_row
    ON reaction_row.post_id = post_row.id
  WHERE post_row.challenge_id = p_challenge_id
    AND post_row.id = ANY(COALESCE(p_post_ids, ARRAY[]::uuid[]))
  GROUP BY post_row.id
  ORDER BY post_row.id;
END;
$function$;

CREATE OR REPLACE FUNCTION public.toggle_challenge_post_reaction(p_post_id uuid)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_user_id uuid := (SELECT auth.uid());
  v_challenge_id uuid;
  v_deleted integer;
BEGIN
  IF v_user_id IS NULL OR p_post_id IS NULL THEN
    RAISE EXCEPTION 'يجب تسجيل الدخول أولاً';
  END IF;

  SELECT post_row.challenge_id
  INTO v_challenge_id
  FROM public.challenge_posts AS post_row
  WHERE post_row.id = p_post_id;

  IF v_challenge_id IS NULL THEN
    RAISE EXCEPTION 'المنشور غير موجود';
  END IF;
  IF NOT public.is_challenge_member(v_challenge_id) THEN
    RAISE EXCEPTION 'لا تملك صلاحية التفاعل مع هذا المنشور';
  END IF;

  DELETE FROM public.challenge_post_reactions AS reaction_row
  WHERE reaction_row.post_id = p_post_id
    AND reaction_row.user_id = v_user_id;
  GET DIAGNOSTICS v_deleted = ROW_COUNT;

  IF v_deleted > 0 THEN
    RETURN false;
  END IF;

  INSERT INTO public.challenge_post_reactions(post_id, user_id)
  VALUES (p_post_id, v_user_id)
  ON CONFLICT (post_id, user_id) DO NOTHING;

  RETURN true;
END;
$function$;

REVOKE ALL ON FUNCTION public.get_challenge_post_reaction_summary(uuid, uuid[])
  FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.toggle_challenge_post_reaction(uuid)
  FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.get_challenge_post_reaction_summary(uuid, uuid[])
  TO authenticated;
GRANT EXECUTE ON FUNCTION public.toggle_challenge_post_reaction(uuid)
  TO authenticated;

-- D-028 treats lightweight reactions as social activity in the comments category.
ALTER TABLE public.user_notifications
  DROP CONSTRAINT IF EXISTS user_notifications_notification_type_check;

ALTER TABLE public.user_notifications
  ADD CONSTRAINT user_notifications_notification_type_check
  CHECK (notification_type IN (
    'join_request',
    'join_result',
    'comment',
    'post_reaction',
    'achievement',
    'challenge_extended',
    'challenge_completed',
    'review_decision',
    'competition_award',
    'friend_request',
    'friend_request_result'
  ));

CREATE OR REPLACE FUNCTION public.notify_post_reaction_event()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
DECLARE
  v_author_id uuid;
  v_challenge_id uuid;
BEGIN
  SELECT post_row.author_id, post_row.challenge_id
  INTO v_author_id, v_challenge_id
  FROM public.challenge_posts AS post_row
  WHERE post_row.id = NEW.post_id;

  IF v_author_id IS NOT NULL THEN
    PERFORM public.create_user_notification(
      v_author_id,
      'post_reaction',
      'comments',
      NEW.user_id,
      v_challenge_id,
      'post',
      NEW.post_id,
      'تفاعل جديد',
      'أعجب أحد المشاركين بمنشورك.',
      'post-reaction:' || NEW.post_id::text || ':' || NEW.user_id::text
    );
  END IF;

  RETURN NEW;
END;
$function$;

REVOKE ALL ON FUNCTION public.notify_post_reaction_event()
  FROM PUBLIC, anon, authenticated;

CREATE TRIGGER challenge_post_reactions_notify_insert
  AFTER INSERT ON public.challenge_post_reactions
  FOR EACH ROW
  EXECUTE FUNCTION public.notify_post_reaction_event();
