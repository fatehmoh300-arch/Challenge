import test from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";

const read = (path) => readFileSync(new URL(path, import.meta.url), "utf8");
const signup = read("../src/app/login/page.tsx");
const callback = read("../src/app/auth/callback/route.ts");
const provider = read("../src/components/app-provider.tsx");
const schema = read("../supabase/migrations/20261127034306_challenge_schema.sql");
const privacy = read("../supabase/migrations/20261128200000_social_relationships_and_profile_privacy.sql");

test("signup creates the profile metadata consumed by the auth trigger", () => {
  assert.match(signup, /auth\.signUp\(\{/);
  assert.match(signup, /data: \{ display_name: name\.trim\(\) \}/);
  assert.match(schema, /create trigger on_auth_user_created_profile after insert on auth\.users/);
  assert.match(schema, /insert into public\.profiles \(id, display_name\)/);
});

test("email confirmation exchanges the code and rejects unsafe redirect targets", () => {
  assert.match(signup, /emailRedirectTo:/);
  assert.match(callback, /exchangeCodeForSession\(code\)/);
  assert.match(callback, /requestedNext\.startsWith\("\/"\).*requestedNext\.startsWith\("\/\/"\)/s);
});

test("authenticated app reads only profile columns installed by the release migrations", () => {
  assert.match(provider, /\.select\("id,display_name,avatar_url,profile_visibility"\)/);
  assert.match(privacy, /ADD COLUMN profile_visibility/);
  assert.match(privacy, /profile_visibility IN \('public', 'friends', 'private'\)/);
});

test("a new authenticated user without challenge memberships is routed to setup", () => {
  assert.match(provider, /if \(!ids\.length\)/);
  assert.match(provider, /setChallenge\(null\); setChallenges\(\[\]\); setMembership\(null\); setHabits\(\[\]\)/);
});

test("auth session proxy refreshes cookies and avoids refresh-event reload loops", () => {
  const proxy = read("../proxy.ts");
  const sessionProxy = read("../src/lib/supabase/proxy.ts");
  assert.match(proxy, /export async function proxy/);
  assert.match(sessionProxy, /supabase\.auth\.getClaims\(\)/);
  assert.match(sessionProxy, /request\.cookies\.getAll\(\)/);
  assert.match(sessionProxy, /response\.cookies\.set/);
  assert.match(provider, /event !== "SIGNED_IN" && event !== "SIGNED_OUT" && event !== "USER_UPDATED"/);
});

test("login explains common auth failures and allows a fresh confirmation email", () => {
  assert.match(signup, /invalid_credentials/);
  assert.match(signup, /email_address_not_authorized/);
  assert.match(signup, /over_email_send_rate_limit/);
  assert.match(signup, /auth\.resend\(/);
  assert.match(signup, /إعادة إرسال رسالة التأكيد/);
});
