-- D-062 / D-081: social relationships and profile visibility foundation.
-- No profile data is exposed by this migration; future read RPCs must enforce
-- public/friends/private through can_view_profile().

ALTER TABLE public.profiles
  ADD COLUMN profile_visibility text NOT NULL DEFAULT 'private'
  CONSTRAINT profiles_profile_visibility_check
  CHECK (profile_visibility IN ('public', 'friends', 'private'));

CREATE TABLE public.user_follows (
  follower_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  followed_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  created_at timestamptz NOT NULL DEFAULT pg_catalog.now(),
  CONSTRAINT user_follows_pkey PRIMARY KEY (follower_id, followed_id),
  CONSTRAINT user_follows_no_self CHECK (follower_id <> followed_id)
);
CREATE INDEX user_follows_followed_created_idx
  ON public.user_follows (followed_id, created_at DESC);

CREATE TABLE public.user_friend_requests (
  id uuid PRIMARY KEY DEFAULT pg_catalog.gen_random_uuid(),
  requester_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  recipient_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  status text NOT NULL DEFAULT 'pending'
    CHECK (status IN ('pending', 'accepted', 'declined', 'canceled')),
  created_at timestamptz NOT NULL DEFAULT pg_catalog.now(),
  responded_at timestamptz,
  CONSTRAINT user_friend_requests_no_self CHECK (requester_id <> recipient_id),
  CONSTRAINT user_friend_requests_response_state_check CHECK (
    (status = 'pending' AND responded_at IS NULL)
    OR (status <> 'pending' AND responded_at IS NOT NULL)
  )
);
CREATE UNIQUE INDEX user_friend_requests_one_pending_pair_idx
  ON public.user_friend_requests (
    LEAST(requester_id, recipient_id),
    GREATEST(requester_id, recipient_id)
  )
  WHERE status = 'pending';
CREATE INDEX user_friend_requests_recipient_status_created_idx
  ON public.user_friend_requests (recipient_id, status, created_at DESC);
CREATE INDEX user_friend_requests_requester_status_created_idx
  ON public.user_friend_requests (requester_id, status, created_at DESC);

CREATE TABLE public.user_friendships (
  user_low_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  user_high_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  created_at timestamptz NOT NULL DEFAULT pg_catalog.now(),
  CONSTRAINT user_friendships_pkey PRIMARY KEY (user_low_id, user_high_id),
  CONSTRAINT user_friendships_canonical_pair CHECK (user_low_id < user_high_id)
);
CREATE INDEX user_friendships_high_user_idx
  ON public.user_friendships (user_high_id, created_at DESC);

ALTER TABLE public.user_follows ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.user_friend_requests ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.user_friendships ENABLE ROW LEVEL SECURITY;

REVOKE ALL PRIVILEGES ON TABLE
  public.user_follows, public.user_friend_requests, public.user_friendships
  FROM PUBLIC, anon, authenticated;
GRANT SELECT ON TABLE
  public.user_follows, public.user_friend_requests, public.user_friendships
  TO authenticated;

CREATE POLICY user_follows_select_participant
  ON public.user_follows FOR SELECT TO authenticated
  USING (follower_id = (SELECT auth.uid()) OR followed_id = (SELECT auth.uid()));
CREATE POLICY user_friend_requests_select_participant
  ON public.user_friend_requests FOR SELECT TO authenticated
  USING (requester_id = (SELECT auth.uid()) OR recipient_id = (SELECT auth.uid()));
CREATE POLICY user_friendships_select_participant
  ON public.user_friendships FOR SELECT TO authenticated
  USING (user_low_id = (SELECT auth.uid()) OR user_high_id = (SELECT auth.uid()));

-- Migration 016 allowed display_name only; add only the privacy preference.
REVOKE INSERT, DELETE ON TABLE public.profiles FROM PUBLIC, anon, authenticated;
REVOKE UPDATE ON TABLE public.profiles FROM PUBLIC, anon, authenticated;
DO $profile_column_acl$
DECLARE profile_column RECORD;
BEGIN
  FOR profile_column IN
    SELECT column_name FROM information_schema.columns
    WHERE table_schema = 'public' AND table_name = 'profiles'
  LOOP
    EXECUTE format(
      'REVOKE UPDATE (%I) ON TABLE public.profiles FROM PUBLIC, anon, authenticated',
      profile_column.column_name
    );
  END LOOP;
END
$profile_column_acl$;
GRANT UPDATE (display_name, profile_visibility) ON TABLE public.profiles TO authenticated;

CREATE OR REPLACE FUNCTION public.are_users_friends(
  p_left_user_id uuid, p_right_user_id uuid
)
RETURNS boolean
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $function$
  SELECT p_left_user_id IS NOT NULL
    AND p_right_user_id IS NOT NULL
    AND p_left_user_id <> p_right_user_id
    AND EXISTS (
      SELECT 1 FROM public.user_friendships AS friendship_row
      WHERE friendship_row.user_low_id = LEAST(p_left_user_id, p_right_user_id)
        AND friendship_row.user_high_id = GREATEST(p_left_user_id, p_right_user_id)
    );
$function$;
REVOKE ALL ON FUNCTION public.are_users_friends(uuid, uuid)
  FROM PUBLIC, anon, authenticated;

-- Boolean-only authorization helper for future profile-read RPCs.
CREATE OR REPLACE FUNCTION public.can_view_profile(p_profile_user_id uuid)
RETURNS boolean
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = ''
AS $function$
DECLARE
  v_viewer_id uuid := (SELECT auth.uid());
  v_visibility text;
BEGIN
  IF v_viewer_id IS NULL OR p_profile_user_id IS NULL THEN RETURN false; END IF;
  IF v_viewer_id = p_profile_user_id THEN RETURN true; END IF;
  SELECT profile_row.profile_visibility INTO v_visibility
  FROM public.profiles AS profile_row
  WHERE profile_row.id = p_profile_user_id;
  IF NOT FOUND THEN RETURN false; END IF;
  IF v_visibility = 'public' THEN RETURN true; END IF;
  IF v_visibility = 'friends' THEN
    RETURN public.are_users_friends(v_viewer_id, p_profile_user_id);
  END IF;
  RETURN false;
END;
$function$;
REVOKE ALL ON FUNCTION public.can_view_profile(uuid)
  FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION public.follow_user(p_target_user_id uuid)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $function$
DECLARE v_user_id uuid := (SELECT auth.uid());
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'يجب تسجيل الدخول أولاً' USING ERRCODE = 'P0001';
  END IF;
  IF p_target_user_id IS NULL OR p_target_user_id = v_user_id THEN
    RAISE EXCEPTION 'لا يمكن متابعة هذا الحساب' USING ERRCODE = 'P0001';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = p_target_user_id) THEN
    RAISE EXCEPTION 'الحساب غير موجود' USING ERRCODE = 'P0001';
  END IF;
  INSERT INTO public.user_follows (follower_id, followed_id)
  VALUES (v_user_id, p_target_user_id)
  ON CONFLICT (follower_id, followed_id) DO NOTHING;
END;
$function$;

CREATE OR REPLACE FUNCTION public.unfollow_user(p_target_user_id uuid)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $function$
DECLARE v_user_id uuid := (SELECT auth.uid());
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'يجب تسجيل الدخول أولاً' USING ERRCODE = 'P0001';
  END IF;
  IF p_target_user_id IS NULL OR p_target_user_id = v_user_id THEN
    RAISE EXCEPTION 'الحساب غير صالح' USING ERRCODE = 'P0001';
  END IF;
  DELETE FROM public.user_follows
  WHERE follower_id = v_user_id AND followed_id = p_target_user_id;
END;
$function$;

CREATE OR REPLACE FUNCTION public.send_friend_request(p_target_user_id uuid)
RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $function$
DECLARE
  v_user_id uuid := (SELECT auth.uid());
  v_request_id uuid;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'يجب تسجيل الدخول أولاً' USING ERRCODE = 'P0001';
  END IF;
  IF p_target_user_id IS NULL OR p_target_user_id = v_user_id THEN
    RAISE EXCEPTION 'لا يمكن إرسال طلب صداقة إلى هذا الحساب' USING ERRCODE = 'P0001';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM public.profiles p WHERE p.id = p_target_user_id) THEN
    RAISE EXCEPTION 'الحساب غير موجود' USING ERRCODE = 'P0001';
  END IF;
  IF public.are_users_friends(v_user_id, p_target_user_id) THEN
    RAISE EXCEPTION 'الحسابان صديقان بالفعل' USING ERRCODE = 'P0001';
  END IF;
  INSERT INTO public.user_friend_requests (requester_id, recipient_id)
  VALUES (v_user_id, p_target_user_id)
  ON CONFLICT DO NOTHING
  RETURNING id INTO v_request_id;
  IF v_request_id IS NULL THEN
    RAISE EXCEPTION 'يوجد طلب صداقة معلّق بين الحسابين' USING ERRCODE = 'P0001';
  END IF;
  RETURN v_request_id;
END;
$function$;

CREATE OR REPLACE FUNCTION public.respond_friend_request(
  p_request_id uuid, p_accept boolean
)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $function$
DECLARE
  v_user_id uuid := (SELECT auth.uid());
  v_request public.user_friend_requests%ROWTYPE;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'يجب تسجيل الدخول أولاً' USING ERRCODE = 'P0001';
  END IF;
  IF p_request_id IS NULL OR p_accept IS NULL THEN
    RAISE EXCEPTION 'بيانات الطلب غير مكتملة' USING ERRCODE = 'P0001';
  END IF;
  SELECT request_row.* INTO v_request
  FROM public.user_friend_requests AS request_row
  WHERE request_row.id = p_request_id AND request_row.status = 'pending'
  FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'طلب الصداقة غير موجود أو تمت معالجته' USING ERRCODE = 'P0001';
  END IF;
  IF v_request.recipient_id <> v_user_id THEN
    RAISE EXCEPTION 'لا تملك صلاحية معالجة طلب الصداقة' USING ERRCODE = 'P0001';
  END IF;
  UPDATE public.user_friend_requests
  SET status = CASE WHEN p_accept THEN 'accepted' ELSE 'declined' END,
      responded_at = pg_catalog.now()
  WHERE id = v_request.id;
  IF p_accept THEN
    INSERT INTO public.user_friendships (user_low_id, user_high_id)
    VALUES (
      LEAST(v_request.requester_id, v_request.recipient_id),
      GREATEST(v_request.requester_id, v_request.recipient_id)
    )
    ON CONFLICT (user_low_id, user_high_id) DO NOTHING;
  END IF;
END;
$function$;

CREATE OR REPLACE FUNCTION public.cancel_friend_request(p_request_id uuid)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $function$
DECLARE
  v_user_id uuid := (SELECT auth.uid());
  v_rows integer;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'يجب تسجيل الدخول أولاً' USING ERRCODE = 'P0001';
  END IF;
  UPDATE public.user_friend_requests
  SET status = 'canceled', responded_at = pg_catalog.now()
  WHERE id = p_request_id AND requester_id = v_user_id AND status = 'pending';
  GET DIAGNOSTICS v_rows = ROW_COUNT;
  IF v_rows <> 1 THEN
    RAISE EXCEPTION 'لا يوجد طلب معلّق تملكه' USING ERRCODE = 'P0001';
  END IF;
END;
$function$;

CREATE OR REPLACE FUNCTION public.remove_friend(p_target_user_id uuid)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $function$
DECLARE v_user_id uuid := (SELECT auth.uid());
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'يجب تسجيل الدخول أولاً' USING ERRCODE = 'P0001';
  END IF;
  IF p_target_user_id IS NULL OR p_target_user_id = v_user_id THEN
    RAISE EXCEPTION 'الحساب غير صالح' USING ERRCODE = 'P0001';
  END IF;
  DELETE FROM public.user_friendships
  WHERE user_low_id = LEAST(v_user_id, p_target_user_id)
    AND user_high_id = GREATEST(v_user_id, p_target_user_id);
END;
$function$;

CREATE OR REPLACE FUNCTION public.get_social_relationship(p_target_user_id uuid)
RETURNS TABLE (
  is_following boolean, is_followed_by boolean, are_friends boolean,
  incoming_request_pending boolean, outgoing_request_pending boolean
)
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = ''
AS $function$
DECLARE v_user_id uuid := (SELECT auth.uid());
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'يجب تسجيل الدخول أولاً' USING ERRCODE = 'P0001';
  END IF;
  IF p_target_user_id IS NULL OR p_target_user_id = v_user_id THEN
    RAISE EXCEPTION 'الحساب غير صالح' USING ERRCODE = 'P0001';
  END IF;
  RETURN QUERY
  SELECT
    EXISTS (SELECT 1 FROM public.user_follows f
      WHERE f.follower_id = v_user_id AND f.followed_id = p_target_user_id),
    EXISTS (SELECT 1 FROM public.user_follows f
      WHERE f.follower_id = p_target_user_id AND f.followed_id = v_user_id),
    public.are_users_friends(v_user_id, p_target_user_id),
    EXISTS (SELECT 1 FROM public.user_friend_requests r
      WHERE r.requester_id = p_target_user_id AND r.recipient_id = v_user_id
        AND r.status = 'pending'),
    EXISTS (SELECT 1 FROM public.user_friend_requests r
      WHERE r.requester_id = v_user_id AND r.recipient_id = p_target_user_id
        AND r.status = 'pending');
END;
$function$;

REVOKE ALL ON FUNCTION public.follow_user(uuid) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.unfollow_user(uuid) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.send_friend_request(uuid) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.respond_friend_request(uuid, boolean) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.cancel_friend_request(uuid) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.remove_friend(uuid) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.get_social_relationship(uuid) FROM PUBLIC, anon, authenticated;

GRANT EXECUTE ON FUNCTION public.follow_user(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.unfollow_user(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.send_friend_request(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.respond_friend_request(uuid, boolean) TO authenticated;
GRANT EXECUTE ON FUNCTION public.cancel_friend_request(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.remove_friend(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION public.get_social_relationship(uuid) TO authenticated;
