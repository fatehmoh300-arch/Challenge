import test from "node:test";
import assert from "node:assert/strict";
import { readFile } from "node:fs/promises";

const relationshipsPage = await readFile(
  new URL("../src/app/(app)/relationships/page.tsx", import.meta.url),
  "utf8",
);
const profilePage = await readFile(
  new URL("../src/app/u/[id]/page.tsx", import.meta.url),
  "utf8",
);
const appShell = await readFile(
  new URL("../src/components/app-shell.tsx", import.meta.url),
  "utf8",
);

test("the social relationship screen reads only rows involving the signed-in user", () => {
  assert.match(relationshipsPage, /user_friend_requests/);
  assert.match(relationshipsPage, /user_friendships/);
  assert.match(relationshipsPage, /user_follows/);
  assert.match(relationshipsPage, /requester_id\.eq\.\$\{user\.id\},recipient_id\.eq\.\$\{user\.id\}/);
  assert.match(relationshipsPage, /user_low_id\.eq\.\$\{user\.id\},user_high_id\.eq\.\$\{user\.id\}/);
  assert.match(relationshipsPage, /profiles/);
  assert.doesNotMatch(relationshipsPage, /select\("\*"\)/);
});

test("the social relationship screen supports all approved relationship actions", () => {
  for (const action of [
    "respond_friend_request",
    "cancel_friend_request",
    "remove_friend",
    "follow_user",
    "unfollow_user",
  ]) {
    assert.match(relationshipsPage, new RegExp(action));
  }
  assert.match(appShell, /href: "\/relationships", label: "العلاقات"/);
});

test("a participant profile can create and manage follow and friendship relationships", () => {
  for (const action of [
    "get_social_relationship",
    "send_friend_request",
    "respond_friend_request",
    "cancel_friend_request",
    "remove_friend",
    "follow_user",
    "unfollow_user",
  ]) {
    assert.match(profilePage, new RegExp(action));
  }
});
