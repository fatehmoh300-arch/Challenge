import test from "node:test";
import assert from "node:assert/strict";
import { readFile } from "node:fs/promises";

const migration = await readFile(
  new URL("../supabase/migrations/20261128172000_separate_general_xp_from_competition.sql", import.meta.url),
  "utf8",
);

function functionSection(signature) {
  const start = migration.indexOf(`CREATE OR REPLACE FUNCTION public.${signature}`);
  assert.notEqual(start, -1, `missing function: ${signature}`);
  const end = migration.indexOf("$function$;", start);
  assert.notEqual(end, -1, `unterminated function: ${signature}`);
  return migration.slice(start, end);
}

test("XP ledger has owner-only reads and no direct API write grants", () => {
  assert.match(migration, /CREATE TABLE IF NOT EXISTS public\.user_xp_ledger/i);
  assert.match(migration, /UNIQUE \(user_id, source_type, source_key\)/i);
  assert.match(migration, /ALTER TABLE public\.user_xp_ledger ENABLE ROW LEVEL SECURITY/i);
  assert.match(
    migration,
    /REVOKE ALL PRIVILEGES ON TABLE public\.user_xp_ledger\s+FROM PUBLIC, anon, authenticated/i,
  );
  assert.match(
    migration,
    /GRANT SELECT ON TABLE public\.user_xp_ledger TO authenticated/i,
  );
  assert.match(
    migration,
    /CREATE POLICY user_xp_ledger_select_own[\s\S]*?FOR SELECT[\s\S]*?TO authenticated[\s\S]*?USING \(user_id = \(SELECT auth\.uid\(\)\)\)/i,
  );
  assert.doesNotMatch(
    migration,
    /GRANT\s+(?:INSERT|UPDATE|DELETE|ALL(?:\s+PRIVILEGES)?)\s+ON TABLE public\.user_xp_ledger\s+TO\s+(?:authenticated|anon|PUBLIC)/i,
  );
});

test("challenge completion is recorded once as an unawarded policy candidate", () => {
  const body = functionSection("capture_challenge_completion_xp_events()");
  assert.match(body, /NEW\.status = 'completed'/i);
  assert.match(body, /OLD\.status IS DISTINCT FROM 'completed'/i);
  assert.match(body, /member_row\.user_id/i);
  assert.match(body, /NULL,\s*'pending_policy'/i);
  assert.match(body, /ON CONFLICT \(user_id, source_type, source_key\) DO NOTHING/i);
  assert.match(
    migration,
    /CREATE TRIGGER challenges_capture_xp_completion[\s\S]*?AFTER UPDATE OF status ON public\.challenges/i,
  );
  assert.match(
    migration,
    /REVOKE ALL ON FUNCTION public\.capture_challenge_completion_xp_events\(\)\s+FROM PUBLIC, anon, authenticated/i,
  );
});

test("achievement events are idempotent and do not assign an unapproved XP amount", () => {
  const body = functionSection("capture_achievement_xp_event()");
  assert.match(body, /NEW\.user_id/i);
  assert.match(body, /NEW\.achievement_key/i);
  assert.match(body, /NULL,\s*'pending_policy'/i);
  assert.match(body, /ON CONFLICT \(user_id, source_type, source_key\) DO NOTHING/i);
  assert.match(
    migration,
    /REVOKE ALL ON FUNCTION public\.capture_achievement_xp_event\(\)\s+FROM PUBLIC, anon, authenticated/i,
  );
});

test("general XP reads only explicitly awarded ledger rows for the signed-in user", () => {
  const body = functionSection("get_my_progress()");
  assert.match(body, /v_uid uuid := \(SELECT auth\.uid\(\)\)/i);
  assert.match(body, /IF v_uid IS NULL THEN/i);
  assert.match(body, /FROM public\.user_xp_ledger AS ledger_row/i);
  assert.match(body, /ledger_row\.status = 'awarded'/i);
  assert.match(body, /WHERE ledger_row\.user_id = v_uid/i);
  assert.doesNotMatch(body, /points_awarded/i);
  assert.match(
    migration,
    /REVOKE ALL ON FUNCTION public\.get_my_progress\(\) FROM PUBLIC, anon/i,
  );
  assert.match(
    migration,
    /GRANT EXECUTE ON FUNCTION public\.get_my_progress\(\) TO authenticated/i,
  );
});

test("the XP migration does not delete existing challenge or progress data", () => {
  assert.doesNotMatch(
    migration,
    /\b(?:DROP TABLE|TRUNCATE|DELETE FROM)\s+public\.(?:challenges|challenge_members|habit_completions|user_achievements)\b/i,
  );
});
