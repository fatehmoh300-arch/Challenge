import test from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";

const communityPage = readFileSync(
  new URL("../src/app/(app)/community/page.tsx", import.meta.url),
  "utf8",
);

test("challenge community resolves peer names through the D-082 identity projection", () => {
  assert.match(
    communityPage,
    /sb\.rpc\(\s*"get_challenge_members"/,
    "Community feed must use the challenge-scoped identity RPC",
  );
  assert.doesNotMatch(
    communityPage,
    /from\(\s*"profiles"\s*\)/,
    "Community feed must not bypass D-062 by selecting peer profile rows",
  );
});
