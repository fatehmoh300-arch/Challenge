import test from "node:test";
import assert from "node:assert/strict";
import { readFile } from "node:fs/promises";

const profilePage = await readFile(
  new URL("../src/app/(app)/profile/page.tsx", import.meta.url),
  "utf8",
);
const appShell = await readFile(
  new URL("../src/components/app-shell.tsx", import.meta.url),
  "utf8",
);

test("the competitive profile is private to the signed-in account", () => {
  assert.match(profilePage, /useApp\(\)/);
  assert.match(profilePage, /const \{ user, profile, challenges, memberships \}/);
  assert.match(profilePage, /rpc\("get_my_progress"\)/);
  assert.match(profilePage, /rpc\("get_my_awards"\)/);
  assert.match(profilePage, /هذه الصفحة تعرض بيانات حسابك لك فقط/);
  assert.doesNotMatch(profilePage, /params\.id|searchParams\.get\(["']user/i);
});

test("the profile page is reachable through the app navigation", () => {
  assert.match(appShell, /href: "\/profile", label: "ملفي"/);
});
