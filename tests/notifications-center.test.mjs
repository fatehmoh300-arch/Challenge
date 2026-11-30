import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import test from "node:test";

const migration = readFileSync(
  new URL("../supabase/migrations/20261130200000_notifications_center.sql", import.meta.url),
  "utf8",
);
const page = readFileSync(
  new URL("../src/app/(app)/notifications/page.tsx", import.meta.url),
  "utf8",
);
const shell = readFileSync(
  new URL("../src/components/app-shell.tsx", import.meta.url),
  "utf8",
);
const styles = readFileSync(
  new URL("../src/app/globals.css", import.meta.url),
  "utf8",
);
const postgresTests = readFileSync(
  new URL("./postgres/security-integration.sql", import.meta.url),
  "utf8",
);

test("D-028 stores private notifications and preferences behind scoped RPCs", () => {
  assert.match(migration, /ALTER TABLE public\.user_notifications ENABLE ROW LEVEL SECURITY/);
  assert.match(migration, /REVOKE ALL PRIVILEGES ON TABLE/);
  assert.match(migration, /UNIQUE \(recipient_id, dedupe_key\)/);
  assert.match(migration, /WHERE notification_row\.recipient_id = v_user_id/);
  assert.match(migration, /CREATE OR REPLACE FUNCTION public\.mark_notification_read/);
  assert.match(migration, /CREATE OR REPLACE FUNCTION public\.mark_all_notifications_read/);
  assert.match(migration, /CREATE OR REPLACE FUNCTION public\.set_notification_preference/);
  assert.match(migration, /ON CONFLICT \(recipient_id, dedupe_key\) DO NOTHING/);
  assert.match(migration, /CREATE TRIGGER habit_completions_notify_review_decision/);
  assert.match(migration, /CREATE TRIGGER challenge_comments_notify_insert/);
});

test("notification inbox and preference controls call authenticated RPCs", () => {
  assert.match(page, /get_my_notifications/);
  assert.match(page, /get_my_notification_preferences/);
  assert.match(page, /mark_notification_read/);
  assert.match(page, /mark_all_notifications_read/);
  assert.match(page, /set_notification_preference/);
  assert.match(page, /preferencesError/);
  assert.match(page, /disabled=\{Boolean\(preferencesError\)/);
  assert.match(page, /قاعدة البيانات لم تُجهّز بعد لمركز الإشعارات/);
  assert.match(page, /Push.*غير مفعّلة/);
  assert.match(page, /تعليقات/);
  assert.match(page, /طلبات الانضمام/);
  assert.match(shell, /href: "\/notifications"/);
  assert.match(shell, /get_unread_notification_count/);
});

test("notification center has mobile layout and recipient-isolation integration coverage", () => {
  assert.match(styles, /notification-page-grid/);
  assert.match(styles, /@media\(max-width:1000px\)/);
  assert.match(postgresTests, /notification_read_isolation/);
  assert.match(postgresTests, /notification_comment_opt_out/);
  assert.match(postgresTests, /notification_review_decision/);
  assert.match(postgresTests, /notification_challenge_completed/);
});
