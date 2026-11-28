import test from "node:test";
import assert from "node:assert/strict";
import { readFile } from "node:fs/promises";

const read = (path) => readFile(new URL(path, import.meta.url), "utf8");

test("challenge creation no longer seeds a December template or fixed habits", async () => {
  const migration = await read("../supabase/migrations/20261127105043_flexible_challenges_progression.sql");
  const start = migration.indexOf("create or replace function public.create_challenge_v2(");
  const end = migration.indexOf("\n$$;", start);
  assert.notEqual(start, -1);
  assert.notEqual(end, -1);
  const createBody = migration.slice(start, end);
  assert.match(createBody, /p_start_date date/);
  assert.match(createBody, /p_end_date date/);
  assert.doesNotMatch(createBody, /insert into public\.habits/i);
  assert.match(migration, /create or replace function public\.create_challenge_goal/);
});

test("multi-challenge memberships and challenge switching are wired in the app", async () => {
  const provider = await read("../src/components/app-provider.tsx");
  const list = await read("../src/app/(app)/challenges/page.tsx");
  assert.match(provider, /memberships: ChallengeMembership\[\]/);
  assert.match(provider, /selectChallenge/);
  assert.match(provider, /\.in\("id", ids\)/);
  assert.match(list, /create_challenge_v2/);
  assert.match(list, /selectChallenge\(item\.id\)/);
});

test("general XP is isolated from challenge points and unapproved values", async () => {
  const migration = await read("../supabase/migrations/20261128172000_separate_general_xp_from_competition.sql");
  const page = await read("../src/app/(app)/achievements/page.tsx");
  const legacyMigration = await read("../supabase/migrations/20261127105043_flexible_challenges_progression.sql");

  assert.match(migration, /CREATE TABLE IF NOT EXISTS public\.user_xp_ledger/i);
  assert.match(migration, /UNIQUE \(user_id, source_type, source_key\)/i);
  assert.match(migration, /status = 'pending_policy'/i);
  assert.match(migration, /status = 'awarded'/i);
  assert.match(migration, /capture_challenge_completion_xp_events/i);
  assert.match(migration, /capture_achievement_xp_event/i);
  assert.match(migration, /ON CONFLICT \(user_id, source_type, source_key\) DO NOTHING/i);
  assert.match(migration, /REVOKE ALL PRIVILEGES ON TABLE public\.user_xp_ledger/i);
  assert.match(migration, /GRANT SELECT ON TABLE public\.user_xp_ledger TO authenticated/i);
  assert.match(migration, /user_id = \(SELECT auth\.uid\(\)\)/i);

  const refreshStart = migration.indexOf("CREATE OR REPLACE FUNCTION public.refresh_user_achievements");
  const progressStart = migration.indexOf("CREATE OR REPLACE FUNCTION public.get_my_progress");
  const refreshBody = migration.slice(refreshStart, progressStart);
  const progressBody = migration.slice(progressStart);
  assert.doesNotMatch(refreshBody, /points_awarded|xp_500/i);
  assert.match(progressBody, /FROM public\.user_xp_ledger/i);
  assert.match(progressBody, /status = 'awarded'/i);
  assert.doesNotMatch(progressBody, /SUM\(completion_row\.points_awarded\)/i);
  assert.match(legacyMigration, /points_awarded/i); // Historical competition calculation is preserved.

  assert.doesNotMatch(page, /xp_500/);
  assert.doesNotMatch(page, /\b(?:100|300|700|1500|3000)\s*XP\b/);
  assert.doesNotMatch(page, /name:"مبتدئ"|name:"ملتزم"|name:"منضبط"|name:"متقدم"|name:"محترف"|name:"أسطوري"/);
  assert.match(page, /لا تتحول نقاط الإنجازات اليومية أو نقاط ترتيب التحدي إلى XP/);
  assert.match(page, /نظام المستويات/);
  assert.match(page, /get_my_progress/);
  assert.match(page, /get_my_awards/);
});

test("challenge completion creates top-three awards and locks further changes", async () => {
  const migration = await read("../supabase/migrations/20261127105043_flexible_challenges_progression.sql");
  assert.match(migration, /create table if not exists public\.challenge_awards/);
  assert.match(migration, /create or replace function public\.set_challenge_status/);
  assert.match(migration, /row_number\(\) over\(order by lb\.points desc/);
  assert.match(migration, /تم اعتماد جوائز التحدّي/);
});

test("community data has RLS and member-only policies", async () => {
  const migration = await read("../supabase/migrations/20261127105043_flexible_challenges_progression.sql");
  assert.match(migration, /alter table public\.challenge_posts enable row level security/);
  assert.match(migration, /alter table public\.challenge_comments enable row level security/);
  assert.match(migration, /public\.is_challenge_member\(challenge_id\)/);
});


test("P0 hardening migration separates lifecycle permissions and secures comments", async () => {
  const migration = await read("../supabase/migrations/20261127143339_p0_security_scoring_integrity.sql");
  assert.match(migration, /REVOKE ALL PRIVILEGES ON TABLE public\.challenges FROM authenticated/i);
  assert.match(migration, /GRANT UPDATE \(reading_book, weekly_reading_goal\)/i);
  assert.match(migration, /challenge_comments_same_challenge_guard/i);
  assert.match(migration, /post_row\.challenge_id = challenge_comments\.challenge_id/i);
  assert.match(migration, /complete_challenge/);
  assert.match(migration, /archive_challenge/);
  assert.match(migration, /RANK\(\) OVER \(ORDER BY leaderboard_row\.points DESC\)/);
});

test("leaderboard SQL counts completion rows separately from awarded points", async () => {
  const migration = await read("../supabase/migrations/20261127143339_p0_security_scoring_integrity.sql");
  assert.match(migration, /COUNT\(completion_row\.habit_id\)::integer AS day_completions/);
  assert.match(migration, /COALESCE\(SUM\(member_day\.day_completions\),\s*0\)::integer AS habits_done/);
  assert.match(migration, /COALESCE\(SUM\(member_day\.day_points\),\s*0\)::integer AS points/);
});


test("P1 review indexes the comment foreign key and hardens trigger RPC identity", async () => {
  const migration = await read("../supabase/migrations/20261127144545_p1_index_and_definer_review.sql");
  assert.match(migration, /idx_challenge_comments_post_challenge/);
  assert.match(migration, /sync_challenge_member_count\(\)\s+SET search_path = pg_catalog/i);
  assert.match(migration, /IF v_uid IS NULL THEN/);
  assert.match(migration, /p_user_id IS DISTINCT FROM v_uid/);
  assert.match(migration, /SET search_path = ''/);
});


test("existing API roles lose RLS-bypassing table and sequence privileges", async () => {
  const migration = await read("../supabase/migrations/20261127145647_p0_global_privilege_hardening.sql");
  assert.match(migration, /REVOKE TRUNCATE, REFERENCES, TRIGGER\s+ON ALL TABLES IN SCHEMA public\s+FROM anon, authenticated/i);
  assert.match(migration, /REVOKE UPDATE\s+ON ALL SEQUENCES IN SCHEMA public\s+FROM anon, authenticated/i);
});


test("legacy comment insert policy compares the actual post and comment challenge IDs", async () => {
  const migration = await read("../supabase/migrations/20261127150140_fix_comment_insert_policy.sql");
  assert.match(migration, /post_row\.id = challenge_comments\.post_id/);
  assert.match(migration, /post_row\.challenge_id = challenge_comments\.challenge_id/);
  assert.doesNotMatch(migration, /post_row\.challenge_id\s*=\s*post_row\.challenge_id/);
});


test("membership, goal and join-request table writes are RPC-only", async () => {
  const migration = await read("../supabase/migrations/20261127150633_p0_revoke_direct_membership_goal_request_writes.sql");
  assert.match(migration, /REVOKE INSERT, UPDATE, DELETE\s+ON TABLE public\.challenge_members/);
  assert.match(migration, /REVOKE INSERT, UPDATE, DELETE\s+ON TABLE public\.habits/);
  assert.match(migration, /REVOKE INSERT\s+ON TABLE public\.challenge_join_requests/);
  assert.match(migration, /status = 'pending'/);
  assert.match(migration, /reviewed_by IS NULL/);
  assert.match(migration, /reviewed_at IS NULL/);
});
