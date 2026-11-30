import test from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";

const communityPage = readFileSync(
  new URL("../src/app/(app)/community/page.tsx", import.meta.url),
  "utf8",
);
const migration = readFileSync(
  new URL("../supabase/migrations/20261130210000_community_replies_reactions.sql", import.meta.url),
  "utf8",
);
const postgresTests = readFileSync(
  new URL("./postgres/security-integration.sql", import.meta.url),
  "utf8",
);

test("community keeps peer identities challenge-scoped and supports one-level replies", () => {
  assert.match(communityPage, /get_challenge_members/);
  assert.doesNotMatch(communityPage, /from\(\s*"profiles"\s*\)/);
  assert.match(communityPage, /parent_comment_id/);
  assert.match(communityPage, /replyingTo/);
  assert.match(communityPage, /رد/);
  assert.match(migration, /parent_row\.parent_comment_id IS NULL/);
  assert.match(migration, /parent_row\.post_id = NEW\.post_id/);
  assert.match(postgresTests, /Nested reply should be rejected/);
});

test("post likes use private reaction rows and return only an aggregate", () => {
  assert.match(communityPage, /get_challenge_post_reaction_summary/);
  assert.match(communityPage, /toggle_challenge_post_reaction/);
  assert.match(communityPage, /reaction_count/);
  assert.match(migration, /REVOKE ALL PRIVILEGES ON TABLE public\.challenge_post_reactions/);
  assert.match(migration, /RETURNS TABLE \(/);
  assert.match(migration, /reacted_by_me boolean/);
  assert.match(postgresTests, /community_reaction_acl/);
  assert.match(postgresTests, /community_reaction_toggle/);
  assert.match(postgresTests, /community_reaction_notification/);
});
