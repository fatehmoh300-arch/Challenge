-- Profiles are created by the auth.users trigger, not by browser clients.
-- The current settings screen edits only display_name. Keep all other profile
-- columns, including identifiers and audit timestamps, server-managed.
REVOKE INSERT, DELETE
  ON TABLE public.profiles
  FROM PUBLIC, anon, authenticated;

REVOKE UPDATE
  ON TABLE public.profiles
  FROM PUBLIC, anon, authenticated;

DO $profile_privileges$
DECLARE
  profile_column RECORD;
BEGIN
  FOR profile_column IN
    SELECT column_name
    FROM information_schema.columns
    WHERE table_schema = 'public'
      AND table_name = 'profiles'
  LOOP
    EXECUTE format(
      'REVOKE UPDATE (%I) ON TABLE public.profiles FROM PUBLIC, anon, authenticated',
      profile_column.column_name
    );
  END LOOP;
END
$profile_privileges$;

-- Keep the one update required by the existing settings page. The row-level
-- profile_update_self policy continues to bind the row to auth.uid().
GRANT UPDATE (display_name)
  ON TABLE public.profiles
  TO authenticated;
