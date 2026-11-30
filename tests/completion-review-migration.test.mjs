import test from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";

const migration = readFileSync(
  new URL("../supabase/migrations/20261128230000_completion_review_workflow.sql", import.meta.url),
  "utf8",
);


const managePage = readFileSync(
  new URL("../src/app/(app)/manage/page.tsx", import.meta.url),
  "utf8",
);

test("challenge management exposes the completion-review policy and reviewer queue", () => {
  assert.match(managePage, /مراجعة إثباتات الإنجاز/);
  assert.match(managePage, /اشتراط مراجعة إثبات الإنجاز قبل احتساب النقاط/);
  assert.match(managePage, /set_challenge_completion_review/);
  assert.match(managePage, /canRules&&<Card/);
  assert.match(managePage, /canReviewCompletions&&<Card/);
  assert.match(managePage, /get_completion_review_queue/);
  assert.match(managePage, /reviewQueue\.map/);
  assert.match(managePage, /row\.evidence_note/);
  assert.match(managePage, /row\.points_snapshot/);
  assert.match(managePage, /ملاحظة المراجع/);
  assert.match(managePage, /review_habit_completion/);
  assert.match(managePage, /p_reviewer_note:reviewNotes/);
});

test("completion review is a separate delegated permission", () => {
  assert.match(migration, /'review_completions'/);
  assert.match(migration, /has_challenge_permission\(p_challenge_id, 'review_completions'\)/);
  assert.match(migration, /NOT public\.has_challenge_permission\(v_challenge_id, 'review_completions'\)/);
  const permissionConstraint = migration.slice(
    migration.indexOf("ADD CONSTRAINT challenge_members_permissions_check"),
    migration.indexOf("CREATE OR REPLACE FUNCTION public.set_challenge_member_access"),
  );
  assert.match(permissionConstraint, /'review_completions'/);
  assert.match(migration, /review_completions/);
  assert.match(migration, /moderate_posts/);
});

test("pending or rejected evidence cannot contribute to achievements, progress or competition", () => {
  const achievements = migration.slice(
    migration.indexOf("CREATE OR REPLACE FUNCTION public.refresh_user_achievements"),
    migration.indexOf("CREATE OR REPLACE FUNCTION public.get_my_progress"),
  );
  const progress = migration.slice(
    migration.indexOf("CREATE OR REPLACE FUNCTION public.get_my_progress"),
    migration.indexOf("CREATE OR REPLACE FUNCTION public.get_challenge_leaderboard"),
  );
  const leaderboard = migration.slice(
    migration.indexOf("CREATE OR REPLACE FUNCTION public.get_challenge_leaderboard"),
  );
  for (const sql of [achievements, progress, leaderboard]) {
    assert.match(sql, /completion_row\.review_status = 'approved'/);
  }
});

test("insert trigger overrides client review state and requires evidence only when configured", () => {
  assert.match(migration, /new\.review_status := 'pending'/);
  assert.match(migration, /new\.review_status := 'approved'/);
  assert.match(migration, /new\.reviewed_by := NULL/);
  assert.match(migration, /NOT BETWEEN 5 AND 1500/);
});

test("review RPC prevents self-review and duplicate decisions", () => {
  assert.match(migration, /v_completion\.user_id = \(SELECT auth\.uid\(\)\)/);
  assert.match(migration, /v_completion\.review_status <> 'pending'/);
  assert.match(migration, /reviewed_by = \(SELECT auth\.uid\(\)\)/);
});

test("review queue returns a limited challenge-scoped projection", () => {
  assert.match(migration, /get_completion_review_queue\(p_challenge_id uuid\)/);
  assert.match(migration, /completion_row\.challenge_id = p_challenge_id/);
  assert.match(migration, /completion_row\.review_status = 'pending'/);
  assert.match(migration, /completion_row\.user_id <> \(SELECT auth\.uid\(\)\)/);
});
