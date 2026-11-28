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
  assert.match(profilePage, /تتحكم في ظهور ملفك من الإعدادات/);
  assert.match(profilePage, /href=\{\`\/u\/\$\{user\?\.id\}\`\}/);
  assert.doesNotMatch(profilePage, /params\.id|searchParams\.get\(["']user/i);
});

test("the profile page is reachable through the app navigation", () => {
  assert.match(appShell, /href: "\/profile", label: "ملفي"/);
});


test("public profile reads are mediated by the privacy-aware profile RPC", async () => {
  const publicProfile = await readFile(
    new URL("../src/app/u/[id]/page.tsx", import.meta.url),
    "utf8",
  );
  assert.match(publicProfile, /rpc\(\s*"get_visible_profile"/);
  assert.match(publicProfile, /p_profile_user_id: profileId/);
  assert.match(publicProfile, /هذا الملف غير موجود أو أن صاحبه لم يسمح لك برؤيته/);
});

test("profile visibility preferences are persisted to the profiles table", async () => {
  const settingsPage = await readFile(
    new URL("../src/app/(app)/settings/page.tsx", import.meta.url),
    "utf8",
  );
  const provider = await readFile(
    new URL("../src/components/app-provider.tsx", import.meta.url),
    "utf8",
  );
  assert.match(settingsPage, /profileVisibility/);
  assert.match(settingsPage, /value="public"/);
  assert.match(settingsPage, /value="friends"/);
  assert.match(settingsPage, /value="private"/);
  assert.match(settingsPage, /profile_visibility:profileVisibility/);
  assert.match(provider, /profile_visibility/);
});
