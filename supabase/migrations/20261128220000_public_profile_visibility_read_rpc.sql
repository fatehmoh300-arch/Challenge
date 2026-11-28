-- D-062: expose a deliberately limited profile projection only to viewers
-- authorized by profile_visibility. Challenge history from private challenges
-- is never shared with external profile viewers, even when the profile itself
-- is public or visible to accepted friends.

CREATE OR REPLACE FUNCTION public.can_view_profile(p_profile_user_id uuid)
RETURNS boolean
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $can_view_profile$
DECLARE
  v_viewer_id uuid := (SELECT auth.uid());
  v_visibility text;
BEGIN
  IF p_profile_user_id IS NULL THEN
    RETURN false;
  END IF;

  SELECT profile_row.profile_visibility
  INTO v_visibility
  FROM public.profiles AS profile_row
  WHERE profile_row.id = p_profile_user_id;

  IF NOT FOUND THEN
    RETURN false;
  END IF;

  -- Public profiles are readable without an authenticated session.
  IF v_viewer_id IS NULL THEN
    RETURN v_visibility = 'public';
  END IF;

  IF v_viewer_id = p_profile_user_id THEN
    RETURN true;
  END IF;

  IF v_visibility = 'public' THEN
    RETURN true;
  END IF;

  IF v_visibility = 'friends' THEN
    RETURN public.are_users_friends(v_viewer_id, p_profile_user_id);
  END IF;

  RETURN false;
END;
$can_view_profile$;

REVOKE ALL ON FUNCTION public.can_view_profile(uuid)
  FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION public.get_visible_profile(p_profile_user_id uuid)
RETURNS TABLE (
  user_id uuid,
  display_name text,
  avatar_url text,
  xp integer,
  achievements jsonb,
  awards jsonb,
  challenge_history jsonb
)
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $visible_profile$
DECLARE
  v_viewer_id uuid := (SELECT auth.uid());
BEGIN
  IF NOT public.can_view_profile(p_profile_user_id) THEN
    RETURN;
  END IF;

  RETURN QUERY
  SELECT
    profile_row.id,
    profile_row.display_name,
    profile_row.avatar_url,
    COALESCE((
      SELECT SUM(xp_row.xp_amount) FILTER (WHERE xp_row.status = 'awarded')::integer
      FROM public.user_xp_ledger AS xp_row
      WHERE xp_row.user_id = profile_row.id
    ), 0)::integer,
    COALESCE((
      SELECT jsonb_agg(
        jsonb_build_object(
          'key', achievement_row.achievement_key,
          'earned_at', achievement_row.earned_at
        )
        ORDER BY achievement_row.earned_at
      )
      FROM public.user_achievements AS achievement_row
      WHERE achievement_row.user_id = profile_row.id
    ), '[]'::jsonb),
    COALESCE((
      SELECT jsonb_agg(
        jsonb_build_object(
          'challenge_id', award_row.challenge_id,
          'challenge_title', challenge_row.title,
          'place', award_row.place,
          'points', award_row.points,
          'awarded_at', award_row.awarded_at
        )
        ORDER BY award_row.awarded_at DESC, award_row.place ASC
      )
      FROM public.challenge_awards AS award_row
      JOIN public.challenges AS challenge_row
        ON challenge_row.id = award_row.challenge_id
      WHERE award_row.user_id = profile_row.id
        AND (
          v_viewer_id = profile_row.id
          OR challenge_row.visibility = 'public'
        )
    ), '[]'::jsonb),
    COALESCE((
      SELECT jsonb_agg(
        jsonb_build_object(
          'challenge_id', challenge_row.id,
          'challenge_title', challenge_row.title,
          'start_date', challenge_row.start_date,
          'end_date', challenge_row.end_date,
          'status', challenge_row.status
        )
        ORDER BY challenge_row.start_date DESC
      )
      FROM public.challenge_members AS member_row
      JOIN public.challenges AS challenge_row
        ON challenge_row.id = member_row.challenge_id
      WHERE member_row.user_id = profile_row.id
        AND (
          v_viewer_id = profile_row.id
          OR challenge_row.visibility = 'public'
        )
    ), '[]'::jsonb)
  FROM public.profiles AS profile_row
  WHERE profile_row.id = p_profile_user_id;
END;
$visible_profile$;

REVOKE ALL ON FUNCTION public.get_visible_profile(uuid)
  FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.get_visible_profile(uuid)
  TO anon, authenticated;
