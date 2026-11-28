-- Enforce D-062 for direct profile-row reads.
-- Challenge-scoped leaderboard/member identity remains a separate contract.
DROP POLICY IF EXISTS profiles_select_self_or_challenge_peers ON public.profiles;
DROP POLICY IF EXISTS profiles_select_challenge_peers ON public.profiles;
DROP POLICY IF EXISTS profile_select_self ON public.profiles;

CREATE POLICY profiles_select_self_or_visible
  ON public.profiles
  FOR SELECT
  TO authenticated
  USING (
    profiles.id = (SELECT auth.uid())
    OR profiles.profile_visibility = 'public'
    OR (
      profiles.profile_visibility = 'friends'
      AND EXISTS (
        SELECT 1
        FROM public.user_friendships AS friendship_row
        WHERE friendship_row.user_low_id = LEAST((SELECT auth.uid()), profiles.id)
          AND friendship_row.user_high_id = GREATEST((SELECT auth.uid()), profiles.id)
      )
    )
  );
