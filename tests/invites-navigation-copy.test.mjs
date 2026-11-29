import test from "node:test";
import assert from "node:assert/strict";
import { readFile } from "node:fs/promises";

const read = (path) => readFile(new URL(path, import.meta.url), "utf8");

test("owner can create and share a challenge-specific invitation link", async () => {
  const page = await read("../src/app/(app)/challenges/page.tsx");
  const schema = await read("../supabase/migrations/20261127034306_challenge_schema.sql");
  assert.match(page, /rpc\("create_invitation"/);
  assert.match(page, /\/invite\/\$\{String\(data\)\}/);
  assert.match(page, /member\?\.role==="owner"/);
  assert.match(page, /navigator\.clipboard\.writeText/);
  assert.match(page, /navigator\.share/);
  assert.match(schema, /create or replace function public\.create_invitation/);
});

test("profile is reachable from the persistent phone navigation", async () => {
  const shell = await read("../src/components/app-shell.tsx");
  assert.match(shell, /mobilePrimaryNav = nav\.filter/);
  assert.match(shell, /"\/profile"/);
});

test("daily scoring explanation uses simple Arabic wording", async () => {
  const page = await read("../src/app/(app)/daily/page.tsx");
  assert.match(page, /لكل هدف عدد نقاط محدد/);
  assert.doesNotMatch(page, /حسب وزن كل هدف/);
});


test("accepting an invitation activates the newly joined challenge", async () => {
  const page = await read("../src/app/invite/[token]/page.tsx");
  assert.match(page, /rpc\("join_challenge"/);
  assert.match(page, /refresh\(data as string\)/);
  assert.match(page, /\/login\?next=\/invite\/\$\{token\}/);
});
