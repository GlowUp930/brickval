// Copies accounts from Clerk to Better Auth. Without --copy it only reports, and needs only CLERK_SECRET_KEY.
//   npm run copy:accounts
//   npm run copy:accounts -- --copy
// Settings come from .env.migration, which Git ignores. Delete that file afterwards.
import type { UserJSON } from "@clerk/nextjs/server";
import { openDatabase } from "../src/lib/auth";
import { clerkDetails, copyClerkUser, type CopyResult } from "../src/lib/clerk-copy";

const { CLERK_SECRET_KEY: key, DATABASE_URL: databaseURL, CLERK_API_URL: clerkURL = "https://api.clerk.com" } = process.env;
const copying = process.argv.includes("--copy");

function stop(message: string): never {
  console.error(message);
  process.exit(1);
}

async function clerk(path: string) {
  const response = await fetch(`${clerkURL}/v1${path}`, { headers: { authorization: `Bearer ${key}`, "clerk-api-version": "2025-11-10" } });
  if (response.status === 401) stop("Clerk refused the key. Check CLERK_SECRET_KEY.");
  if (!response.ok) stop(`Clerk replied with error ${response.status}. Nothing more was copied. Try again.`);
  return response.json();
}

async function everyone(): Promise<UserJSON[]> {
  const users: UserJSON[] = [];
  while (true) {
    // Oldest first, so people who sign up meanwhile land on the last page.
    const query = new URLSearchParams({ limit: "500", order_by: "+created_at" });
    if (users.length) query.set("starting_after", users.at(-1)!.id);
    const page: UserJSON[] = await clerk(`/users?${query}`);
    users.push(...page);
    if (page.length < 500) return users;
  }
}

function list(title: string, users: UserJSON[]) {
  console.log(`${title}: ${users.length}`);
  for (const { id } of users) console.log(`  ${id}`);
}

if (!key) stop("Add CLERK_SECRET_KEY to .env.migration. It is in Clerk's dashboard, under API keys.");
if (copying && !databaseURL) stop("Add DATABASE_URL to .env.migration. It is Supabase's transaction pooler address.");
if (copying && key.startsWith("sk_test_") && !/^(127\.0\.0\.1|localhost)$/.test(new URL(databaseURL!).hostname)) {
  stop("This key opens Clerk's test accounts. They cannot be copied into a real database.");
}

const users = await everyone();
const { total_count: total } = await clerk("/users/count");
const details = new Map(users.map((user) => [user.id, clerkDetails(user)]));
const of = (user: UserJSON) => details.get(user.id)!;
const owners = new Map<string, number>();
for (const { email } of details.values()) if (email) owners.set(email, (owners.get(email) ?? 0) + 1);
const isShared = (user: UserJSON) => (owners.get(of(user).email ?? "") ?? 0) > 1;

console.log(`Accounts in Clerk: ${total}`);
if (total !== users.length) console.log(`Accounts read: ${users.length}. Someone joined or left meanwhile, so run this again.`);
const using = (provider: string) => users.filter((user) => of(user).links.some((link) => link.startsWith(`${provider}:`))).length;
console.log(`Sign in with Apple: ${using("apple")}, Google: ${using("google")}, a password: ${users.filter((user) => user.password_enabled).length}`);
// Once signed out, they get back in only if their Apple or Google account has the same address.
const emailOnly = users.filter((user) => !of(user).links.length);
const active = emailOnly.filter((user) => (user.last_active_at ?? 0) > Date.now() - 30 * 86_400_000);
console.log(`Email only, neither Apple nor Google: ${emailOnly.length}, active in the last 30 days: ${active.length}`);
console.log("\nTo settle before copying:");
list("No email address", users.filter((user) => !of(user).email));
list("Email used by more than one account", users.filter(isShared));
list("More than one email address", users.filter((user) => user.email_addresses.length > 1));
list("Email not verified", users.filter((user) => of(user).email && !of(user).emailVerified));
list("Apple or Google not verified by Clerk", users.filter((user) => of(user).hasUnverifiedLink));
list("Signs in with something else", users.filter((user) => of(user).otherProviders.length));
list("Banned", users.filter((user) => user.banned));

if (!copying) {
  console.log("\nNothing was copied. This was only a report.");
  process.exit();
}

const database = openDatabase(databaseURL!, 10);
const results = new Map<string, CopyResult>();
const waiting = [...users];
await Promise.all(Array.from({ length: 10 }, async () => {
  for (let user = waiting.shift(); user; user = waiting.shift()) {
    results.set(user.id, await copyClerkUser(database, user));
  }
})).catch((error: Error) => stop(`\nThe copy stopped: ${error.message}\nIt is safe to run it again.`));

const { rows } = await database.query(`SELECT u.id, u.email, u."emailVerified" AS verified,
  array(SELECT "providerId" || ':' || "accountId" FROM better_auth.account WHERE "userId" = u.id) AS links FROM better_auth."user" u`);
const copies = new Map<string, { email: string; verified: boolean; links: string[] }>(rows.map((row) => [row.id, row]));
const joined = new Set(rows.flatMap((row) => row.links));
const matches = (user: UserJSON) => {
  const [copy, { email, links }] = [copies.get(user.id), of(user)];
  switch (results.get(user.id)) {
    case "linked": return joined.has(`clerk:${user.id}`);
    case "newer_here": return Boolean(copy);
    default: return copy?.email === email && copy.verified && links.every((link) => copy.links.includes(link));
  }
};
const withResult = (...wanted: string[]) => users.filter((user) => wanted.includes(results.get(user.id)!));
const copied = withResult("copied", "linked", "newer_here");
const wrong = copied.filter((user) => !matches(user));

console.log("\nNot copied:");
list("No email address", withResult("no_email"));
list("Email not verified", withResult("unverified_email"));
list("Deleted by its owner", withResult("deleted"));
list("Banned", withResult("banned"));
list("Email, Apple ID or Google ID belongs to someone else here", withResult("conflict"));
console.log(`\nJoined to an account made in the new app: ${withResult("linked").length}`);
console.log(`${copied.length - wrong.length} of ${copied.length} copied accounts match Clerk.`);
if (wrong.length) list("Do not match", wrong);
process.exit(wrong.length || withResult("conflict").length ? 1 : 0);
