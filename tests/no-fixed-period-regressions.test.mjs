import test from "node:test";
import assert from "node:assert/strict";
import { readFile } from "node:fs/promises";

const paths = [
  "../src/app/login/page.tsx",
  "../src/app/setup/page.tsx",
  "../src/app/(app)/dashboard/page.tsx",
  "../src/app/(app)/calendar/page.tsx",
  "../src/app/(app)/stats/page.tsx",
];

test("challenge-facing screens do not present a fixed December 2026 period", async () => {
  for (const path of paths) {
    const source = await readFile(new URL(path, import.meta.url), "utf8");
    assert.doesNotMatch(
      source,
      /DECEMBER\s*[·-]\s*2026|ديسمبر\s*(?:2026|٢٠٢٦)|2026-12-(?:01|31)/i,
      `fixed December period remains in ${path}`,
    );
  }
});

test("login branding communicates flexible challenges rather than a fixed duration", async () => {
  const login = await readFile(new URL(paths[0], import.meta.url), "utf8");
  assert.match(login, /مسارات متعددة للإنجاز والتنافس/);
  assert.doesNotMatch(login, /31\s*يوماً/);
});
