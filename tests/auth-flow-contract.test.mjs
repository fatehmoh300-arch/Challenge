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
  assert.match(signup, /auth\.signUp\(\{\s*email,\s*password/);
  assert.match(signup, /data:\s*\{\s*display_name:\s*name\.trim\(\)\s*\}/);
  assert.match(schema, /create trigger on_auth_user_created_profile after insert on auth\.users/);
  assert.match(schema, /insert into public\.profiles \(id, display_name\)/);
});

test("email confirmation exchanges the code and rejects unsafe redirect targets", () => {
  assert.match(signup, /emailRedirectTo:\s*`\$\{window\.location\.origin\}\/auth\/callback/);
  assert.match(callback, /exchangeCodeForSession\(code\)/);
  assert.match(callback, /requestedNext\.startsWith\("\/"\).*requestedNext\.startsWith\("\/\/"\)/s);
});

test("authenticated app reads only profile columns installed by the release migrations", () => {
  assert.match(provider, /\.select\("id,display_name,avatar_url,profile_visibility"\)/);
  assert.match(privacy, /add column if not exists profile_visibility/);
  assert.match(privacy, /profile_visibility in \('public','friends','private'\)/);
});

test("a new authenticated user without challenge memberships is routed to setup", () => {
  assert.match(provider, /if \(!ids\.length\)/);
  assert.match(provider, /setChallenge\(null\); setChallenges\(\[\]\); setMembership\(null\); setHabits\(\[\]\)/);
});
