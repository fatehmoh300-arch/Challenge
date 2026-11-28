import test from "node:test";
import assert from "node:assert/strict";
import { readFile } from "node:fs/promises";

// Static migration contracts only. These assertions do not execute PostgreSQL,
// emulate independent JWT sessions, or replace multi-account acceptance tests.
const read = (path) => readFile(new URL(path, import.meta.url), "utf8");

const schema = await read("../supabase/migrations/20261127034306_challenge_schema.sql");
const access = await read("../supabase/migrations/20261127034323_hardening_and_scoring.sql");
const publicCatalog = await read("../supabase/migrations/20261127052044_public_challenge_policy_tuning.sql");
const foundation = await read("../supabase/migrations/20261127105043_flexible_challenges_progression.sql");
const validatorMigration = await read("../supabase/migrations/20261127144545_p1_index_and_definer_review.sql");
const security = await read("../supabase/migrations/20261127143339_p0_security_scoring_integrity.sql");
const membershipHardening = await read("../supabase/migrations/20261127150633_p0_revoke_direct_membership_goal_request_writes.sql");
const commentFix = await read("../supabase/migrations/20261127150140_fix_comment_insert_policy.sql");
const xp = await read("../supabase/migrations/20261128172000_separate_general_xp_from_competition.sql");
const profileHardening = await read("../supabase/migrations/20261128183000_harden_profile_column_privileges.sql");

function functionBlock(sql, functionName) {
  const start = sql.search(
    new RegExp(`CREATE OR REPLACE FUNCTION public\\.${functionName}\\s*\\(`, "i"),
  );
  assert.notEqual(start, -1, `missing function public.${functionName}`);
  const tail = sql.slice(start);
  const terminator = tail.search(/\n\$(?:function)?\$;/i);
  assert.notEqual(terminator, -1, `could not locate end of public.${functionName}`);
  return tail.slice(0, terminator);
}

test("permission checks bind the actor to auth.uid and an actual challenge membership", () => {
  const body = functionBlock(foundation, "has_challenge_permission");
  assert.match(body, /cm\.user_id\s*=\s*\(select auth\.uid\(\)\)/i);
  assert.match(body, /c\.owner_user_id\s*=\s*\(select auth\.uid\(\)\)/i);
  assert.match(body, /p_permission\s*=\s*any\(cm\.permissions\)/i);
  assert.match(body, /cm\.challenge_id\s*=\s*c\.id/i);
});

test("only the challenge owner can assign roles and delegated permissions", () => {
  const body = functionBlock(security, "set_challenge_member_access");
  assert.match(body, /challenge_row\.owner_user_id\s*=\s*\(SELECT auth\.uid\(\)\)/i);
  assert.match(body, /p_role\s+NOT IN\s*\('moderator',\s*'assistant',\s*'member'\)/i);
  assert.match(body, /COALESCE\(p_permissions, ARRAY\[\]::text\[\]\)\s*<@\s*ARRAY\[/i);
  assert.match(body, /'manage_rules'/);
  assert.match(body, /'complete_challenge'/);
  assert.match(body, /'archive_challenge'/);
  assert.match(body, /member_row\.user_id\s*<>\s*\(/i);
});

test("delegated member managers cannot remove the owner or another administrator", () => {
  const body = functionBlock(security, "remove_challenge_member");
  assert.match(body, /IF\s+p_user_id\s*=\s*v_owner_user_id\s+THEN/i);
  assert.match(body, /IF\s+NOT\s+v_is_owner\s+THEN/i);
  assert.match(body, /has_challenge_permission\(p_challenge_id,\s*'manage_members'\)/i);
  assert.match(body, /IF\s+v_target_role\s*<>\s*'member'\s+THEN/i);
});

test("rule editing does not implicitly grant challenge completion or archival", () => {
  const body = functionBlock(security, "set_challenge_status");
  assert.match(body, /p_status\s*=\s*'completed'[\s\S]*?has_challenge_permission\(p_challenge_id,\s*'complete_challenge'\)/i);
  assert.match(body, /p_status\s*=\s*'archived'[\s\S]*?has_challenge_permission\(p_challenge_id,\s*'archive_challenge'\)/i);
  assert.match(body, /v_owner_user_id\s*<>\s*\(SELECT auth\.uid\(\)\)/i);
  assert.doesNotMatch(body, /has_challenge_permission\(p_challenge_id,\s*'manage_rules'\)/i);
  assert.match(body, /v_old_status\s*=\s*'completed'[\s\S]*?p_status\s*=\s*'completed'[\s\S]*?RETURN/i);
});

test("private challenges and challenge content remain member-scoped", () => {
  assert.match(
    publicCatalog,
    /CREATE POLICY challenge_select_member[\s\S]*?USING\s*\([\s\S]*?public\.is_challenge_member\(id\)[\s\S]*?visibility\s*=\s*'public'/i,
  );
  assert.match(
    foundation,
    /CREATE POLICY challenge_posts_member_select[\s\S]*?USING\s*\(public\.is_challenge_member\(challenge_id\)\)/i,
  );
  assert.match(
    foundation,
    /CREATE POLICY challenge_comments_member_select[\s\S]*?USING\s*\(public\.is_challenge_member\(challenge_id\)\)/i,
  );
  const membersRpc = functionBlock(foundation, "get_challenge_members");
  assert.match(membersRpc, /IF\s+NOT\s+public\.is_challenge_member\(p_challenge_id\)/i);
});

test("join-request review requires delegated authority and only reviews pending requests", () => {
  const review = functionBlock(foundation, "review_challenge_join_request");
  assert.match(review, /has_challenge_permission\(r\.challenge_id,\s*'manage_join_requests'\)/i);
  assert.match(review, /r\.status\s*<>\s*'pending'/i);
  assert.match(review, /reviewed_by\s*=\s*\(select auth\.uid\(\)\)/i);
  assert.match(membershipHardening, /REVOKE INSERT\s+ON TABLE public\.challenge_join_requests\s+FROM authenticated/i);
  assert.match(membershipHardening, /status\s*=\s*'pending'/i);
  assert.match(membershipHardening, /reviewed_by\s+IS NULL/i);
  assert.match(membershipHardening, /reviewed_at\s+IS NULL/i);
});

test("clients cannot forge another user's identity in daily/reading records", () => {
  const validator = functionBlock(validatorMigration, "validate_user_day");
  assert.match(validator, /v_uid\s+uuid\s*:=\s*\(SELECT auth\.uid\(\)\)/i);
  assert.match(validator, /p_user_id\s+IS DISTINCT FROM\s+v_uid/i);
  assert.match(schema, /CREATE POLICY daily_insert_own[\s\S]*?WITH CHECK\s*\(user_id\s*=\s*auth\.uid\(\)\s+and\s+public\.is_challenge_member\(challenge_id\)\)/i);
  assert.match(schema, /CREATE POLICY completion_insert_own[\s\S]*?WITH CHECK\s*\(user_id\s*=\s*auth\.uid\(\)\s+and\s+public\.is_challenge_member\(challenge_id\)\)/i);
  assert.match(schema, /CREATE POLICY reading_insert_own[\s\S]*?WITH CHECK\s*\(user_id\s*=\s*auth\.uid\(\)\s+and\s+public\.is_challenge_member\(challenge_id\)\)/i);
  assert.match(access, /CREATE POLICY members_select_self[\s\S]*?USING\s*\(user_id\s*=\s*\(select auth\.uid\(\)\)\)/i);
});

test("membership, challenge goals and join-request mutations cannot bypass validated RPCs", () => {
  assert.match(membershipHardening, /REVOKE INSERT, UPDATE, DELETE\s+ON TABLE public\.challenge_members\s+FROM authenticated/i);
  assert.match(membershipHardening, /REVOKE INSERT, UPDATE, DELETE\s+ON TABLE public\.habits\s+FROM authenticated/i);
  assert.match(membershipHardening, /REVOKE INSERT\s+ON TABLE public\.challenge_join_requests\s+FROM authenticated/i);
});

test("comments must reference a post from the same challenge", () => {
  assert.match(commentFix, /post_row\.id\s*=\s*challenge_comments\.post_id/i);
  assert.match(commentFix, /post_row\.challenge_id\s*=\s*challenge_comments\.challenge_id/i);
  assert.doesNotMatch(commentFix, /post_row\.challenge_id\s*=\s*post_row\.challenge_id/i);
});

test("client roles cannot award XP directly and repeated source events are idempotent", () => {
  assert.match(xp, /UNIQUE\s*\(user_id,\s*source_type,\s*source_key\)/i);
  assert.match(xp, /REVOKE ALL PRIVILEGES ON TABLE public\.user_xp_ledger\s+FROM PUBLIC, anon, authenticated/i);
  assert.match(xp, /GRANT SELECT ON TABLE public\.user_xp_ledger TO authenticated/i);
  assert.match(xp, /CREATE POLICY user_xp_ledger_select_own[\s\S]*?USING\s*\(user_id\s*=\s*\(SELECT auth\.uid\(\)\)\)/i);
  assert.match(xp, /ON CONFLICT\s*\(user_id, source_type, source_key\) DO NOTHING/i);
  assert.match(xp, /ledger_row\.status\s*=\s*'awarded'/i);
  assert.doesNotMatch(functionBlock(xp, "get_my_progress"), /points_awarded/i);
});


test("assistant and moderator authority comes only from explicit permissions", () => {
  const permissionCheck = functionBlock(foundation, "has_challenge_permission");
  assert.match(permissionCheck, /p_permission\s*=\s*any\(cm\.permissions\)/i);
  assert.doesNotMatch(permissionCheck, /cm\.role\s*=\s*'(?:assistant|moderator)'/i);
  assert.match(
    security,
    /NOT\s+is_announcement[\s\S]*?has_challenge_permission\(challenge_id,\s*'publish_posts'\)/i,
  );
  assert.match(
    foundation,
    /challenge_posts_author_or_moderator_delete[\s\S]*?has_challenge_permission\(challenge_id,\s*'moderate_posts'\)/i,
  );
  assert.match(
    foundation,
    /challenge_comments_author_or_moderator_delete[\s\S]*?has_challenge_permission\(challenge_id,\s*'moderate_posts'\)/i,
  );
});


test("challenge row updates are restricted to the two legacy reading settings", () => {
  assert.match(
    security,
    /REVOKE ALL PRIVILEGES ON TABLE public\.challenges FROM authenticated/i,
  );
  assert.match(
    security,
    /GRANT UPDATE\s*\(reading_book, weekly_reading_goal\)\s+ON TABLE public\.challenges TO authenticated/i,
  );
  assert.doesNotMatch(
    security,
    /GRANT UPDATE\s+ON TABLE public\.challenges TO authenticated/i,
  );
});

test("official announcement permission guard is restrictive, not an independent allow policy", () => {
  assert.match(
    security,
    /CREATE POLICY challenge_posts_announcement_permission_guard[\s\S]*?AS RESTRICTIVE[\s\S]*?FOR INSERT[\s\S]*?WITH CHECK\s*\([\s\S]*?NOT is_announcement[\s\S]*?has_challenge_permission\(challenge_id,\s*'publish_posts'\)/i,
  );
  assert.match(
    foundation,
    /CREATE POLICY challenge_posts_member_insert[\s\S]*?FOR INSERT[\s\S]*?WITH CHECK\s*\([\s\S]*?author_id\s*=\s*\(select auth\.uid\(\)\)[\s\S]*?is_challenge_member\(challenge_id\)/i,
  );
});

test("challenge leaderboard RPC checks caller membership before returning competition rows", () => {
  const leaderboard = functionBlock(security, "get_challenge_leaderboard");
  assert.match(leaderboard, /IF\s+NOT\s+public\.is_challenge_member\(p_challenge_id\)\s+THEN/i);
  assert.match(leaderboard, /WHERE member_row\.challenge_id\s*=\s*p_challenge_id/i);
});


test("challenge row updates are restricted to the two legacy reading settings", () => {
  assert.match(
    security,
    /REVOKE ALL PRIVILEGES ON TABLE public\.challenges FROM authenticated/i,
  );
  assert.match(
    security,
    /GRANT UPDATE\s*\(reading_book, weekly_reading_goal\)\s+ON TABLE public\.challenges TO authenticated/i,
  );
  assert.doesNotMatch(
    security,
    /GRANT UPDATE\s+ON TABLE public\.challenges TO authenticated/i,
  );
});

test("official announcement permission guard is restrictive, not an independent allow policy", () => {
  assert.match(
    security,
    /CREATE POLICY challenge_posts_announcement_permission_guard[\s\S]*?AS RESTRICTIVE[\s\S]*?FOR INSERT[\s\S]*?WITH CHECK\s*\([\s\S]*?NOT is_announcement[\s\S]*?has_challenge_permission\(challenge_id,\s*'publish_posts'\)/i,
  );
  assert.match(
    foundation,
    /CREATE POLICY challenge_posts_member_insert[\s\S]*?FOR INSERT[\s\S]*?WITH CHECK\s*\([\s\S]*?author_id\s*=\s*\(select auth\.uid\(\)\)[\s\S]*?is_challenge_member\(challenge_id\)/i,
  );
});

test("challenge leaderboard RPC checks caller membership before returning competition rows", () => {
  const leaderboard = functionBlock(security, "get_challenge_leaderboard");
  assert.match(leaderboard, /IF\s+NOT\s+public\.is_challenge_member\(p_challenge_id\)\s+THEN/i);
  assert.match(leaderboard, /WHERE member_row\.challenge_id\s*=\s*p_challenge_id/i);
});


test("profile writes are limited to the signed-in user's display name", () => {
  assert.match(
    profileHardening,
    /REVOKE INSERT, DELETE\s+ON TABLE public\.profiles\s+FROM PUBLIC, anon, authenticated/i,
  );
  assert.match(
    profileHardening,
    /REVOKE UPDATE\s+ON TABLE public\.profiles\s+FROM PUBLIC, anon, authenticated/i,
  );
  assert.match(
    profileHardening,
    /GRANT UPDATE\s*\(display_name\)\s+ON TABLE public\.profiles\s+TO authenticated/i,
  );
  assert.doesNotMatch(
    profileHardening,
    /GRANT UPDATE\s+ON TABLE public\.profiles\s+TO authenticated/i,
  );
  assert.match(
    schema,
    /CREATE POLICY profile_update_self[\s\S]*?FOR UPDATE TO authenticated[\s\S]*?USING\s*\(id\s*=\s*auth\.uid\(\)\)[\s\S]*?WITH CHECK\s*\(id\s*=\s*auth\.uid\(\)\)/i,
  );
});
