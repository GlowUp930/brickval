// Runs the real server against a throwaway PostgreSQL and checks who each request belongs to.
// Clerk, Apple, Google and Supabase's API are stand-ins on this computer. Nothing live is called.
// Set BRICKVAL_AUDIT_PG_BIN if PostgreSQL is not Homebrew's version 17.
import assert from "node:assert/strict";
import { execFile, execFileSync, spawn } from "node:child_process";
import { createHash, createHmac, createSign, createVerify, generateKeyPairSync, type KeyObject } from "node:crypto";
import { mkdtempSync, readFileSync, rmSync } from "node:fs";
import { createServer, type IncomingMessage } from "node:http";
import { type AddressInfo } from "node:net";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { fileURLToPath } from "node:url";
import pg from "pg";

const root = fileURLToPath(new URL("../", import.meta.url));
const bin = process.env.BRICKVAL_AUDIT_PG_BIN ?? "/opt/homebrew/opt/postgresql@17/bin";
const temp = mkdtempSync(join(tmpdir(), "bv-sign-in-"));
const freePort = () => new Promise<number>((done) => {
  const probe = createServer().listen(0, "127.0.0.1", () => {
    const { port } = probe.address() as AddressInfo;
    probe.close(() => done(port));
  });
});
let checks = 0;
function check(label: string, actual: unknown, expected: unknown) {
  assert.deepEqual(actual, expected, label);
  checks++;
}

// Signing keys. "stranger" signs the forged tokens.
const keys = Object.fromEntries(["clerk", "apple", "google", "stranger"].map((name) =>
  [name, generateKeyPairSync("rsa", { modulusLength: 2048 })]));
const jwks = (name: string) => ({ keys: [{ ...keys[name].publicKey.export({ format: "jwk" }), kid: name, alg: "RS256", use: "sig" }] });
const seconds = () => Math.floor(Date.now() / 1000);
function jwt(kid: string, claims: object, key: KeyObject = keys[kid].privateKey) {
  const body = [{ alg: "RS256", typ: "JWT", kid }, claims].map((part) => Buffer.from(JSON.stringify(part)).toString("base64url")).join(".");
  return `${body}.${createSign("sha256").update(body).sign(key, "base64url")}`;
}
const clerkToken = (userID: string, { age = 0, key }: { age?: number; key?: KeyObject } = {}) => jwt("clerk", {
  iss: "https://stand-in.clerk.accounts.dev", sub: userID, sid: "sess_test", iat: seconds() - age, nbf: seconds() - age - 5, exp: seconds() - age + 60,
}, key);
const appleToken = (claims: object, key?: KeyObject) => jwt("apple", {
  iss: "https://appleid.apple.com", aud: "com.brickval.app", iat: seconds(), exp: seconds() + 600, email_verified: "true", ...claims,
}, key);
const googleToken = (claims: object) => jwt("google", {
  iss: "https://accounts.google.com", aud: "ios-client.apps.googleusercontent.com", iat: seconds(), exp: seconds() + 600, email_verified: true, ...claims,
});

// The key Apple gives us for Sign in with Apple.
const appleKey = generateKeyPairSync("ec", { namedCurve: "P-256" });

const databasePort = await freePort();
const data = join(temp, "data");
const run = (name: string, ...args: string[]) => execFileSync(join(bin, name), args,
  // PostgreSQL does not start on a Mac without a locale.
  { stdio: ["ignore", "ignore", "pipe"], env: { ...process.env, LC_ALL: "C" } });
run("initdb", "-D", data, "-A", "trust", "-U", "postgres", "--no-locale", "-E", "UTF8");
run("pg_ctl", "-D", data, "-l", join(temp, "postgres.log"), "-o", `-c unix_socket_directories='' -h 127.0.0.1 -p ${databasePort}`, "-w", "start");
// The server and the copy script use the sign-in login, which reaches only part of the database.
const databaseURL = `postgresql://brickvalue_sign_in@127.0.0.1:${databasePort}/postgres`;
const db = new pg.Pool({ connectionString: `postgresql://postgres@127.0.0.1:${databasePort}/postgres` });
const rows = async (text: string, values: unknown[] = []) => (await db.query(text, values)).rows;

// Made-up accounts, in the form Clerk sends them.
type MadeUp = { email?: string; verified?: boolean; others?: string[]; apple?: string; google?: string; linkVerified?: boolean; created?: number; updated?: number; banned?: boolean; active?: number; first_name?: string };
const DAY = 86_400_000;
const start = Date.now() - 100 * DAY;
function clerkUser(id: string, { email, verified = true, others = [], apple, google, linkVerified = true, created = start, updated = created, banned = false, active, first_name = "Brick" }: MadeUp) {
  const status = (isVerified: boolean) => ({ status: isVerified ? "verified" : "unverified" });
  return {
    id, object: "user", first_name, last_name: null, banned, password_enabled: false, created_at: created, updated_at: updated, last_active_at: active ?? null,
    primary_email_address_id: email ? "main" : null,
    email_addresses: [...(email ? [{ id: "main", email_address: email, verification: status(verified) }] : []),
      ...others.map((address, index) => ({ id: `other-${index}`, email_address: address, verification: status(true) }))],
    external_accounts: Object.entries({ apple, google }).filter(([, account]) => account).map(([provider, account]) =>
      ({ object: "external_account", provider: `oauth_${provider}`, provider_user_id: account, verification: status(linkVerified) })),
  };
}
let clerkUsers = [
  ...Array.from({ length: 1100 }, (_, index) => clerkUser(`user_crowd${index}`, { email: `crowd${index}@example.com`, created: start + index })),
  clerkUser("user_copied", { email: "Copied@Example.com", apple: "apple-1", created: start - 5 * DAY }),
  clerkUser("user_google", { email: "googler@example.com", google: "google-9", active: Date.now() }),
  clerkUser("user_unproven", { email: "unproven@example.com", google: "google-unproven", linkVerified: false }),
  clerkUser("user_nomail", { apple: "apple-nomail" }),
  clerkUser("user_shared_a", { email: "shared@example.com", verified: false, created: start - DAY }),
  clerkUser("user_shared_b", { email: "Shared@example.com" }),
  clerkUser("user_squatter", { email: "owner@example.com", verified: false, active: Date.now() - 31 * DAY }),
  clerkUser("user_two", { email: "main@example.com", others: ["second@example.com"], active: Date.now() - 2 * DAY }),
  clerkUser("user_gone", { email: "gone@example.com", active: Date.now() - 29 * DAY }),
  clerkUser("user_banned", { email: "banned@example.com", banned: true }),
];

// The outside world.
const deletedFromClerk: string[] = [];
const unexpected: string[] = [];
let clerkWorks = true;
/** Codes from Apple's sheet that were not used yet, and whose they are. */
const appleCodes = new Map<string, string>();
const cancelledAtApple: string[] = [];
let appleWorks = true;
/** Apple's own checks on a request. */
function appleAccepts({ client_id, client_secret }: Record<string, string>) {
  const [header, claims, signature] = client_secret.split(".");
  const read = (part: string) => JSON.parse(Buffer.from(part, "base64url").toString());
  const { iss, aud, sub, iat, exp } = read(claims);
  return createVerify("sha256").update(`${header}.${claims}`).verify({ key: appleKey.publicKey, dsaEncoding: "ieee-p1363" }, signature, "base64url")
    && read(header).alg === "ES256" && read(header).kid === "APPLEKEY01" && iss === "4CQHLZBSU7" && aud === "https://appleid.apple.com"
    && sub === "com.brickval.app" && client_id === sub && iat <= seconds() && exp > seconds() && exp - seconds() < 15_777_000;
}
async function supabaseAPI(request: IncomingMessage, url: URL, body: Record<string, unknown>) {
  const name = pg.escapeIdentifier(url.pathname.split("/").at(-1)!);
  if (url.pathname.includes("/rpc/")) {
    const args = Object.keys(body).map((key, index) => `${pg.escapeIdentifier(key)} => $${index + 1}`).join(", ");
    return (await rows(`SELECT to_jsonb(${name}(${args})) AS result`, Object.values(body)))[0].result;
  }
  const filters = [...url.searchParams].filter(([, value]) => /^(eq|gt)\./.test(value));
  const where = filters.length ? `WHERE ${filters.map(([key, value], index) =>
    `${pg.escapeIdentifier(key)} ${value.startsWith("eq.") ? "=" : ">"} $${index + 1}`).join(" AND ")}` : "";
  const values = filters.map(([, value]) => value.slice(3));
  if (request.method === "GET") return rows(`SELECT * FROM ${name} ${where}`, values);
  const columns = Object.keys(body).map((key) => pg.escapeIdentifier(key));
  if (request.method === "PATCH") {
    const changes = columns.map((column, index) => `${column} = $${values.length + index + 1}`).join(", ");
    return rows(`UPDATE ${name} SET ${changes} ${where} RETURNING *`, [...values, ...Object.values(body)]);
  }
  return rows(`INSERT INTO ${name} (${columns}) VALUES (${columns.map((_, index) => `$${index + 1}`)}) ON CONFLICT DO NOTHING RETURNING *`, Object.values(body));
}
const standIn = createServer(async (request, response) => {
  const chunks: Buffer[] = [];
  for await (const chunk of request) chunks.push(chunk);
  const url = new URL(request.url!, "http://stand-in");
  const send = (status: number, value: unknown) => response.writeHead(status, { "content-type": "application/json" }).end(JSON.stringify(value));
  try {
    const text = Buffer.concat(chunks).toString();
    const isForm = request.headers["content-type"]?.startsWith("application/x-www-form-urlencoded");
    const body = isForm ? Object.fromEntries(new URLSearchParams(text)) : text ? JSON.parse(text) : {};
    if (url.pathname.startsWith("/rest/v1/")) return send(200, await supabaseAPI(request, url, body));
    if (url.pathname.startsWith("/v1/users") && request.method === "GET") {
      if (request.headers.authorization !== "Bearer sk_test_standin") return send(401, {});
      if (url.pathname === "/v1/users/count") return send(200, { object: "total_count", total_count: clerkUsers.length });
      check("accounts are read oldest first", url.searchParams.get("order_by"), "+created_at");
      const inOrder = clerkUsers.toSorted((a, b) => a.created_at - b.created_at || (a.id < b.id ? -1 : 1));
      const from = inOrder.findIndex(({ id }) => id === url.searchParams.get("starting_after")) + 1;
      return send(200, inOrder.slice(from, from + Math.min(500, Number(url.searchParams.get("limit") ?? 10))));
    }
    if (url.pathname === "/v1/jwks") return send(200, jwks("clerk"));
    if (url.pathname.startsWith("/v1/users/") && request.method === "DELETE") {
      if (!clerkWorks) return send(500, { errors: [{ message: "outage" }] });
      deletedFromClerk.push(url.pathname.split("/").at(-1)!);
      return send(404, { errors: [{ message: "not found" }] });
    }
    if (url.pathname === "/appleid.apple.com/auth/keys") return send(200, jwks("apple"));
    if (url.pathname === "/appleid.apple.com/auth/token") {
      if (!appleAccepts(body)) return send(400, { error: "invalid_client" });
      const appleID = appleCodes.get(body.code);
      if (!appleID || body.grant_type !== "authorization_code") return send(400, { error: "invalid_grant" });
      appleCodes.delete(body.code);
      return send(200, { access_token: `access-${appleID}`, token_type: "Bearer", expires_in: 3600, refresh_token: `refresh-${appleID}`, id_token: appleToken({ sub: appleID }) });
    }
    if (url.pathname === "/appleid.apple.com/auth/revoke") {
      if (!appleAccepts(body)) return send(400, { error: "invalid_client" });
      if (!appleWorks) return send(500, {});
      cancelledAtApple.push(body.token);
      return response.writeHead(200).end();
    }
    if (url.pathname === "/www.googleapis.com/oauth2/v3/certs") return send(200, jwks("google"));
    unexpected.push(`${request.method} ${url.pathname}`);
    send(404, {});
  } catch (error) {
    unexpected.push(`${request.method} ${url.pathname}: ${(error as Error).message}`);
    send(500, { message: (error as Error).message });
  }
}).listen(0, "127.0.0.1");
await new Promise((done) => standIn.once("listening", done));
const standInURL = `http://127.0.0.1:${(standIn.address() as AddressInfo).port}`;

const port = await freePort();
const site = `http://localhost:${port}`;
const webhookSecret = Buffer.from("stand-in-webhook-secret");
let log = "";
let stopServer = async () => {};
async function startServer(settings: Record<string, string>) {
  log = "";
  const server = spawn(process.execPath, ["node_modules/next/dist/bin/next", "dev", "-H", "localhost", "-p", String(port)], { cwd: root, detached: true, env: {
    ...process.env, NODE_ENV: "development", NEXT_TELEMETRY_DISABLED: "1",
    NODE_OPTIONS: `--require ${join(root, "tests/fixtures/stand-in-fetch.cjs")}`, STAND_IN_URL: standInURL,
    NEXT_PUBLIC_SUPABASE_URL: standInURL, SUPABASE_SERVICE_ROLE_KEY: "stand-in", REVENUECAT_SECRET_API_KEY: "",
    NEXT_PUBLIC_CLERK_PUBLISHABLE_KEY: `pk_test_${Buffer.from("stand-in.clerk.accounts.dev$").toString("base64")}`,
    CLERK_SECRET_KEY: "sk_test_standin", CLERK_API_URL: standInURL, CLERK_WEBHOOK_SIGNING_SECRET: `whsec_${webhookSecret.toString("base64")}`,
    ...settings,
  } });
  stopServer = async () => {
    if (server.exitCode !== null || server.signalCode !== null) return;
    const stopped = new Promise((done) => server.once("exit", done));
    process.kill(-server.pid!, "SIGTERM");
    await stopped;
  };
  server.stdout.on("data", (chunk) => { log += chunk; });
  server.stderr.on("data", (chunk) => { log += chunk; });
  const deadline = Date.now() + 60_000;
  while (!/Ready in/.test(log)) {
    if (Date.now() > deadline || server.exitCode !== null) throw new Error("The test server did not start");
    await new Promise((done) => setTimeout(done, 100));
  }
}
const betterAuthSettings = {
  DATABASE_URL: databaseURL, BETTER_AUTH_SECRET: "stand-in-secret-stand-in-secret-32", BETTER_AUTH_URL: site,
  GOOGLE_IOS_CLIENT_ID: "ios-client.apps.googleusercontent.com",
  // On one line, the way it is pasted into Vercel.
  APPLE_KEY_ID: "APPLEKEY01", APPLE_PRIVATE_KEY: appleKey.privateKey.export({ type: "pkcs8", format: "pem" }).toString().replaceAll("\n", "\\n"),
};

/** Runs the copy script the way a person would. */
function copyAccounts(args: string[], settings: Record<string, string> = {}) {
  return new Promise<{ code: number; output: string }>((done) => {
    execFile(process.execPath, ["node_modules/tsx/dist/cli.mjs", "scripts/copy-clerk-accounts.mts", ...args], {
      cwd: root, env: { ...process.env, CLERK_SECRET_KEY: "sk_test_standin", CLERK_API_URL: standInURL, DATABASE_URL: databaseURL, BETTER_AUTH_SECRET: "", ...settings },
    }, (error, stdout, stderr) => done({ code: error ? Number(error.code) : 0, output: stdout + stderr }));
  });
}

let address = 0;
async function call(method: string, path: string, { token, authorization, body, from, headers }: {
  token?: string; authorization?: string; body?: unknown; from?: string; headers?: Record<string, string>;
} = {}) {
  const response = await fetch(site + path, {
    method,
    headers: {
      "content-type": "application/json", "x-forwarded-for": from ?? `198.51.100.${++address % 250}`,
      ...(token ? { authorization: `Bearer ${token}` } : {}), ...(authorization ? { authorization } : {}), ...headers,
    },
    body: method === "GET" ? undefined : typeof body === "string" ? body : JSON.stringify(body ?? {}),
  });
  const text = await response.text();
  let json: Record<string, unknown> | null = null;
  try { json = JSON.parse(text); } catch { /* Not every reply is JSON. */ }
  return { status: response.status, json };
}
const addUser = async (id: string, email: string) => {
  await rows("INSERT INTO users(id, is_pro) VALUES ($1, true)", [id]);
  await rows(`INSERT INTO better_auth."user"(id, name, email, "emailVerified") VALUES ($1, '', $2, true)`, [id, email]);
};
const social = (provider: string, token: string, from?: string) => call("POST", "/api/auth/sign-in/social", { body: { provider, idToken: { token } }, from });
async function signIn(provider: "apple" | "google", email: string, accountID = `${provider}-${email}`) {
  const { status, json } = await social(provider, (provider === "apple" ? appleToken : googleToken)({ sub: accountID, email, name: "Brick" }));
  check(`${provider} signs in ${email}`, status, 200);
  return { token: json!.token as string, id: (json!.user as { id: string }).id };
}
/** Device registration stores the account it was made by. */
async function whoIs(token: string) {
  const deviceID = `device-${++address}`;
  await call("POST", "/api/mobile/notifications/devices", { token, body: { deviceID, apnsToken: "token", environment: "sandbox" } });
  return (await rows("SELECT clerk_user_id FROM notification_devices WHERE device_id = $1", [deviceID]))[0]?.clerk_user_id;
}

try {
  await db.query(`CREATE ROLE anon; CREATE ROLE authenticated; CREATE ROLE service_role;
    CREATE SCHEMA storage; CREATE TABLE storage.buckets(id text PRIMARY KEY, name text, public boolean);`);
  await db.query(readFileSync(join(root, "supabase/schema.sql"), "utf8"));
  // Running the migration again is harmless.
  await db.query(readFileSync(join(root, "supabase/migrations/20261231000000_better_auth.sql"), "utf8"));

  // The sign-in login can do its job and nothing else.
  await rows("ALTER ROLE brickvalue_sign_in LOGIN");
  await rows("INSERT INTO service_rate_limits(key, window_start, used) VALUES ('scan:someone', now(), 5)");
  const login = new pg.Pool({ connectionString: databaseURL });
  const attempt = (sql: string) => login.query(sql).then(({ rowCount }) => rowCount, (error) => error.code);
  for (const { name } of await rows("SELECT tablename AS name FROM pg_tables WHERE schemaname = 'public'")) {
    if (name === "account_deletion_requests" || name === "service_rate_limits") continue;
    check(`the sign-in login cannot read ${name}`, await attempt(`SELECT * FROM public.${name}`), "42501");
  }
  check("the sign-in login cannot give itself Pro", await attempt("SELECT public.apply_subscription_entitlement('me', 'apple', true, 1, 'event')"), "42501");
  check("the sign-in login cannot undo a deletion request", await attempt("DELETE FROM public.account_deletion_requests"), "42501");
  check("the sign-in login cannot see other limits", await attempt("SELECT * FROM public.service_rate_limits"), 0);
  check("the sign-in login cannot change other limits", await attempt("SELECT public.consume_service_rate_limit('scan:someone', 9, now(), 60)"), "42501");
  check("the sign-in login cannot make tables", await attempt("CREATE TABLE better_auth.extra(id int)"), "42501");
  await login.end();

  // The tables are what this version of Better Auth expects, and the public API's roles cannot reach them.
  Object.assign(process.env, betterAuthSettings);
  const { auth } = await import("../src/lib/auth");
  const { getMigrations } = await import("better-auth/db/migration");
  const missing = await getMigrations(auth!.options);
  check("no table is missing", [missing.toBeCreated, missing.toBeAdded], [[], []]);
  for (const role of ["anon", "authenticated", "service_role"]) {
    check(`${role} cannot reach the accounts`, (await rows("SELECT has_schema_privilege($1, 'better_auth', 'USAGE') AS allowed", [role]))[0].allowed, false);
  }

  // The report reads Clerk and changes nothing. It needs no database.
  const copies = async () => (await rows(`SELECT count(*)::int AS n FROM better_auth."user"`))[0].n;
  await rows("INSERT INTO account_deletion_requests(user_hash) VALUES ($1)", [createHash("sha256").update("user_gone").digest("hex")]);
  const report = await copyAccounts([], { DATABASE_URL: "" });
  check("the report runs", report.code, 0);
  check("the report counts everyone", /Accounts in Clerk: 1110\b/.test(report.output), true);
  check("the report counts people with only an email", /Email only, neither Apple nor Google: 1107, active in the last 30 days: 2\b/.test(report.output), true);
  for (const line of [/No email address: 1\n +user_nomail\n/, /Email used by more than one account: 2\n +user_shared_a\n +user_shared_b\n/, /More than one email address: 1\n +user_two\n/,
    /Email not verified: 2\n +user_shared_a\n +user_squatter\n/, /not verified by Clerk: 1\n +user_unproven\n/, /Banned: 1\n +user_banned\n/, /Nothing was copied/]) {
    check(`the report says ${line}`, line.test(report.output), true);
  }
  check("the report names no email address", report.output.includes("@"), false);
  check("the report copies nobody", await copies(), 0);
  check("a missing key is explained", /CLERK_SECRET_KEY/.test((await copyAccounts([], { CLERK_SECRET_KEY: "" })).output), true);
  const wrongKey = await copyAccounts([], { CLERK_SECRET_KEY: "sk_test_wrong" });
  check("a refused key is explained", [wrongKey.code, /Clerk refused/.test(wrongKey.output)], [1, true]);
  check("a missing database is explained", /DATABASE_URL/.test((await copyAccounts(["--copy"], { DATABASE_URL: "" })).output), true);
  const wrongPlace = await copyAccounts(["--copy"], { DATABASE_URL: "postgresql://nobody@db.example.com/postgres" });
  check("test accounts cannot go into a real database", [wrongPlace.code, /test accounts/i.test(wrongPlace.output)], [1, true]);

  // The copy.
  const copied = await copyAccounts(["--copy"]);
  check("the copy runs", [copied.code, /1105 of 1105 copied accounts match Clerk/.test(copied.output)], [0, true]);
  check("everyone it can copy is copied", await copies(), 1105);
  const copyOf = async (id: string) => (await rows(`SELECT name, email, "emailVerified" AS verified, "createdAt" AS created,
    (SELECT array_agg("providerId" || ':' || "accountId") FROM better_auth.account WHERE "userId" = u.id) AS links FROM better_auth."user" u WHERE id = $1`, [id]))[0];
  check("the details are kept", await copyOf("user_copied"), { name: "Brick", email: "copied@example.com", verified: true, created: new Date(start - 5 * DAY), links: ["apple:apple-1"] });
  check("Google is kept", (await copyOf("user_google")).links, ["google:google-9"]);
  check("an unproven link is left out", (await copyOf("user_unproven")).links, null);
  check("the proven owner gets a shared email", [await copyOf("user_shared_a"), (await copyOf("user_shared_b")).verified], [undefined, true]);
  for (const id of ["user_nomail", "user_gone", "user_banned"]) check(`${id} is not copied`, await copyOf(id), undefined);
  check("skipped accounts are listed", /user_shared_a/.test(copied.output) && /user_nomail/.test(copied.output) && /user_gone/.test(copied.output), true);

  // It can run again: newer details win, whichever side they are on.
  await rows(`UPDATE better_auth."user" SET name = 'Changed here', "updatedAt" = now() WHERE id = 'user_google'`);
  clerkUsers = clerkUsers.map((user) => user.id === "user_two" ? clerkUser("user_two", { email: "main@example.com", first_name: "Changed there", updated: Date.now() }) : user);
  const again = await copyAccounts(["--copy"]);
  check("a second copy adds nobody", [again.code, await copies()], [0, 1105]);
  check("newer details here are kept", (await copyOf("user_google")).name, "Changed here");
  check("newer details in Clerk are copied", (await copyOf("user_two")).name, "Changed there");

  await startServer(betterAuthSettings);

  // Signing in.
  const { token, id: newUser } = await signIn("google", "Builder@Example.com");
  check("Apple and Google with one email are one account", (await signIn("apple", "builder@example.com")).id, newUser);
  // Signing in by email is gone. People who joined that way get their account back through either button.
  check("Apple finds an account that joined by email", (await signIn("apple", "crowd10@example.com")).id, "user_crowd10");
  check("so does Google", (await signIn("google", "crowd11@example.com")).id, "user_crowd11");
  for (const path of ["email-code", "sign-in/email-otp", "email-otp/send-verification-otp", "email-otp/reset-password"]) {
    check(`${path} is not served`, (await call("POST", `/api/auth/${path}`, { body: { email: "crowd12@example.com", otp: "123456", type: "sign-in" } })).status, 404);
  }
  for (const path of ["sign-in/email", "sign-up/email"]) {
    const { json } = await call("POST", `/api/auth/${path}`, { headers: { origin: site }, body: { email: "crowd12@example.com", password: "long enough password", name: "" } });
    check(`${path} is off`, /^EMAIL_PASSWORD_(SIGN_UP_)?DISABLED$/.test(String(json?.code)), true);
  }
  await rows("INSERT INTO users(id, is_pro) VALUES ($1, true)", [newUser]);
  const [{ days }] = await rows(`SELECT extract(day FROM "expiresAt" - now())::int AS days FROM better_auth.session WHERE token = $1`, [token]);
  check("a sign-in lasts a year", days, 364);

  // Every route takes both kinds of sign-in and refuses bad ones.
  await rows("INSERT INTO users(id, is_pro) VALUES ('user_copied', true)");
  const outdated = await signIn("google", "outdated@example.com");
  await rows(`UPDATE better_auth.session SET "expiresAt" = now() - interval '1 day' WHERE token = $1`, [outdated.token]);
  const signIns = { Clerk: clerkToken("user_copied"), "Better Auth": token };
  const refused: Record<string, string> = {
    "expired Clerk": `Bearer ${clerkToken("user_copied", { age: 3600 })}`,
    "forged Clerk": `Bearer ${clerkToken("user_copied", { key: keys.stranger.privateKey })}`,
    "expired Better Auth": `Bearer ${outdated.token}`,
    "unknown Better Auth": `Bearer ${"x".repeat(32)}`,
    "badly signed Better Auth": `Bearer ${token}.${Buffer.from("forged").toString("base64")}`,
    "forged purchase": "StoreKit forged",
  };
  const routes: [string, string, number][] = [
    ["POST", "/api/mobile/collection-history", 400],
    ["POST", "/api/mobile/subscription/sync", 200],
    ["POST", "/api/mobile/monetization", 400],
    ["DELETE", "/api/mobile/notifications/devices", 400],
  ];
  for (const [method, path, expected] of routes) {
    for (const [kind, token] of Object.entries(signIns)) check(`${path} accepts ${kind}`, (await call(method, path, { token })).status, expected);
    for (const [kind, authorization] of Object.entries(refused)) check(`${path} refuses ${kind}`, (await call(method, path, { authorization })).status, 401);
  }
  for (const [kind, token] of Object.entries(signIns)) check(`referrals accept ${kind}`, (await call("GET", "/api/mobile/referrals", { token })).status === 401, false);
  check("referrals refuse a forged sign-in", (await call("GET", "/api/mobile/referrals", { authorization: refused["forged Clerk"] })).status, 401);
  check("a Clerk sign-in is that account", await whoIs(signIns.Clerk), "user_copied");
  check("a Better Auth sign-in is that account", await whoIs(token), newUser);
  check("a survey is stored under the account", (await call("POST", "/api/mobile/feedback/surveys", { token, body: {
    surveyType: "cancellation", dedupeKey: "survey-1", anonymousID: "installation-1", cancellationReason: "price", successfulScanCount: 3, appVersion: "1.18", appBuild: "206",
  } })).json, { recorded: true });
  check("the survey belongs to them", (await rows("SELECT clerk_user_id FROM product_feedback"))[0].clerk_user_id, newUser);

  // Using the app renews the sign-in.
  await rows(`UPDATE better_auth.session SET "expiresAt" = now() + interval '30 days' WHERE token = $1`, [token]);
  await whoIs(token);
  check("use renews a sign-in", (await rows(`SELECT "expiresAt" > now() + interval '360 days' AS renewed FROM better_auth.session WHERE token = $1`, [token]))[0].renewed, true);

  // Apple and Google find the copied account by their own ID first, then by a verified email.
  const idOf = async (reply: ReturnType<typeof call>) => ((await reply).json?.user as { id: string } | undefined)?.id;
  check("Apple finds the copied account", await idOf(social("apple", appleToken({ sub: "apple-1", email: "hidden@privaterelay.appleid.com" }))), "user_copied");
  check("Google finds it by email", await idOf(social("google", googleToken({ sub: "google-1", email: "copied@example.com", name: "Copied" }))), "user_copied");
  check("an unverified email finds nothing", (await social("google", googleToken({ sub: "google-2", email: "copied@example.com", email_verified: false }))).status, 401);
  check("another app's Apple sign-in is refused", (await social("apple", appleToken({ sub: "apple-1", email: "a@example.com", aud: "com.other.app" }))).status, 401);
  check("a forged Apple sign-in is refused", (await social("apple", appleToken({ sub: "apple-1", email: "a@example.com" }, keys.stranger.privateKey))).status, 401);
  check("no second account was made", (await rows(`SELECT count(*)::int AS n FROM better_auth."user" WHERE email LIKE '%copied%' OR email LIKE 'hidden%'`))[0].n, 1);

  // Someone signed up on Clerk with another person's email and never proved it.
  const owner = await signIn("google", "owner@example.com");
  check("the owner of an email does not land in a stranger's account", owner.id === "user_squatter", false);

  // The quiet swap.
  const swap = (authorization?: string) => call("POST", "/api/auth/swap", { authorization });
  const swapped = await swap(`Bearer ${clerkToken("user_copied")}`);
  check("a Clerk sign-in is swapped", swapped.status, 200);
  check("the swap keeps the account", await whoIs(swapped.json!.token as string), "user_copied");
  check("and says whose it is", swapped.json!.user, { id: "user_copied", email: "copied@example.com" });
  check("an account that is not copied yet stays on Clerk", (await swap(`Bearer ${clerkToken("user_new")}`)).status, 409);
  check("the stranger cannot follow the owner in", (await swap(`Bearer ${clerkToken("user_squatter")}`)).status, 409);
  check("no account is made by a swap", (await rows(`SELECT count(*)::int AS n FROM better_auth."user" WHERE id = 'user_new'`))[0].n, 0);
  for (const [kind, authorization] of Object.entries({ ...refused, "a Better Auth sign-in": `Bearer ${token}` })) check(`the swap refuses ${kind}`, (await swap(authorization)).status, 401);
  check("the swap refuses nobody", (await swap()).status, 401);
  await addUser("user_leaving", "leaving@example.com");
  await rows("INSERT INTO account_deletion_requests(user_hash) VALUES ($1)", [createHash("sha256").update("user_leaving").digest("hex")]);
  check("the swap refuses an account being deleted", (await swap(`Bearer ${clerkToken("user_leaving")}`)).status, 409);

  // Deleting an account removes it everywhere, and a failure can be retried.
  const leaving = await signIn("google", "goodbye@example.com");
  await rows("INSERT INTO users(id, is_pro) VALUES ($1, true)", [leaving.id]);
  clerkWorks = false;
  check("a failed deletion says so", (await call("POST", "/api/delete-account", { token: leaving.token })).status, 503);
  clerkWorks = true;
  check("it can be retried", (await call("POST", "/api/delete-account", { token: leaving.token })).status, 200);
  check("Clerk was told", deletedFromClerk.includes(leaving.id), true);
  const left = async (id: string) => (await rows(`SELECT (SELECT count(*) FROM better_auth."user" WHERE id = $1)
    + (SELECT count(*) FROM better_auth.session WHERE "userId" = $1) + (SELECT count(*) FROM better_auth.account WHERE "userId" = $1)
    + (SELECT count(*) FROM users WHERE id = $1) AS n`, [id]))[0].n;
  check("nothing is left", await left(leaving.id), "0");
  check("the sign-in is gone", (await call("POST", "/api/delete-account", { token: leaving.token })).status, 401);
  // For Sign in with Apple, deleting the account also cancels Apple's permission. Apple's sheet gives the app a code for that.
  const waysIn = async (token: string) => ((await call("GET", "/api/auth/list-accounts", { token })).json as unknown as { providerId: string }[]).map(({ providerId }) => providerId);
  const staying = await signIn("google", "staying@example.com");
  const builder = await signIn("apple", "seven@example.com", "apple-7");
  check("the app can tell who uses Apple", [await waysIn(builder.token), await waysIn(staying.token)], [["apple"], ["google"]]);
  const deleteWith = async (appleCode: unknown) => {
    const { status, json } = await call("POST", "/api/delete-account", { token: builder.token, body: { appleCode } });
    return [status, json?.error, (await copyOf(builder.id))?.links, cancelledAtApple];
  };
  const nothingDone = [502, "apple_not_confirmed", ["apple:apple-7"], []];
  check("a code Apple does not know deletes nothing", await deleteWith("made-up"), nothingDone);
  appleCodes.set("code-other", "apple-8");
  check("nor does another person's code", await deleteWith("code-other"), nothingDone);
  appleCodes.set("code-outage", "apple-7");
  appleWorks = false;
  check("nor does an outage at Apple", await deleteWith("code-outage"), nothingDone);
  appleWorks = true;
  appleCodes.set("code-7", "apple-7");
  check("the right code cancels Apple's permission and deletes the account", await deleteWith("code-7"), [200, undefined, undefined, ["refresh-apple-7"]]);
  check("nothing is left of it", await left(builder.id), "0");
  const withoutApple = await signIn("apple", "nine@example.com", "apple-9");
  check("without a code the account is still deleted", [(await call("POST", "/api/delete-account", { token: withoutApple.token })).status, await left(withoutApple.id), cancelledAtApple.length], [200, "0", 1]);
  let messages = 0;
  const fromClerk = (type: string, data: object, signedBy = webhookSecret) => {
    const [id, time, body] = [`msg_${++messages}`, String(seconds()), JSON.stringify({ type, object: "event", data })];
    const signature = createHmac("sha256", signedBy).update(`${id}.${time}.${body}`).digest("base64");
    return call("POST", "/api/webhook/clerk", { body, headers: { "svix-id": id, "svix-timestamp": time, "svix-signature": `v1,${signature}` } });
  };
  const deletedUser = (id: string) => ({ id, object: "user", deleted: true });
  check("an unsigned Clerk message is refused", (await fromClerk("user.deleted", deletedUser("user_copied"), Buffer.from("forged"))).status, 400);
  check("a refused message deletes nothing", await left("user_copied") === "0", false);
  check("deleting in Clerk is heard", (await fromClerk("user.deleted", deletedUser("user_copied"))).status, 200);
  check("and removes the account here", await left("user_copied"), "0");

  // Clerk's messages keep the copy current, even late, repeated or out of order.
  const now = Date.now();
  const late = clerkUser("user_late", { email: "late@example.com", google: "google-late", updated: now });
  check("a new sign-up is heard", (await fromClerk("user.created", late)).status, 200);
  check("and copied", (await copyOf("user_late")).links, ["google:google-late"]);
  check("a repeated message is fine", (await fromClerk("user.created", late)).status, 200);
  check("a new sign-up can be swapped", (await swap(`Bearer ${clerkToken("user_late")}`)).status, 200);
  await fromClerk("user.updated", clerkUser("user_late", { email: "moved@example.com", updated: now + 2000 }));
  await fromClerk("user.updated", clerkUser("user_late", { email: "late@example.com", google: "google-late", updated: now + 1000 }));
  const moved = await copyOf("user_late");
  check("the newest message wins", [moved.email, moved.links], ["moved@example.com", null]);
  await fromClerk("user.updated", clerkUser("user_copied", { email: "copied@example.com", apple: "apple-1", updated: now + 5000 }));
  check("a late message does not bring back a deleted account", await copyOf("user_copied"), undefined);
  await fromClerk("user.updated", clerkUser("user_late", { email: "moved@example.com", updated: now + 3000, banned: true }));
  check("a banned account loses its copy", await copyOf("user_late"), undefined);

  // Someone who joined in the new app then signs up again in an old version.
  const joined = await signIn("google", "joined@example.com");
  const unproven = clerkUser("user_impostor", { email: "joined@example.com", verified: false });
  check("an unproven email is not linked", [(await fromClerk("user.created", unproven)).status, (await swap(`Bearer ${clerkToken("user_impostor")}`)).status], [200, 409]);
  await fromClerk("user.created", clerkUser("user_unsure", { email: "unsure@example.com", verified: false, updated: now }));
  check("an unproven email is not copied", await copyOf("user_unsure"), undefined);
  await fromClerk("user.updated", clerkUser("user_unsure", { email: "unsure@example.com", updated: now + 1000 }));
  check("it is copied once proven", (await copyOf("user_unsure")).verified, true);
  const second = clerkUser("user_second", { email: "joined@example.com" });
  check("a proven one is linked", [(await fromClerk("user.created", second)).status, await copyOf("user_second")], [200, undefined]);
  const joinedSwap = (await swap(`Bearer ${clerkToken("user_second")}`)).json!;
  check("and swaps to the account they have", await whoIs(joinedSwap.token as string), joined.id);
  check("so the app can tell it is another one", joinedSwap.user, { id: joined.id, email: "joined@example.com" });
  check("a repeat keeps one link", [(await fromClerk("user.updated", second)).status, (await copyOf(joined.id)).links.sort()], [200, ["clerk:user_second", "google:google-joined@example.com"]]);
  check("deleting the account", (await call("POST", "/api/delete-account", { token: joined.token })).status, 200);
  check("deletes the second Clerk account too", deletedFromClerk.slice(-2).sort(), [joined.id, "user_second"].sort());
  await fromClerk("user.updated", clerkUser("user_second", { email: "joined@example.com", updated: now + 9000 }));
  check("and it does not come back", await copyOf("user_second"), undefined);
  await rows(`INSERT INTO better_auth."user"(id, name, email, "emailVerified") VALUES ('strangerhere', '', 'newcomer@example.com', false)`);
  check("nobody is joined to an account whose email was never proved", [(await fromClerk("user.created", clerkUser("user_newcomer", { email: "newcomer@example.com" }))).status, (await copyOf("strangerhere")).links], [503, null]);
  const byGoogle = await idOf(social("google", googleToken({ sub: "google-42", email: "viagoogle@example.com", name: "Via" })));
  await fromClerk("user.created", clerkUser("user_same_google", { email: "elsewhere@example.com", google: "google-42" }));
  check("the same Google account is the same person", (await copyOf(byGoogle!)).links.sort(), ["clerk:user_same_google", "google:google-42"]);
  await fromClerk("user.deleted", deletedUser("user_same_google"));
  check("deleting the second one keeps the first", (await copyOf(byGoogle!)).links, ["google:google-42"]);
  check("a Google account is never on two accounts", [(await fromClerk("user.updated", clerkUser("user_crowd2", { email: "crowd2@example.com", google: "google-42", updated: now }))).status, (await copyOf("user_crowd2")).links], [503, null]);
  await social("google", googleToken({ sub: "google-c1", email: "crowd1@example.com", name: "Crowd" }));
  await fromClerk("user.updated", clerkUser("user_crowd1", { email: "crowd1@example.com", updated: now + 9000 }));
  check("a link made here is kept", (await copyOf("user_crowd1")).links, ["google:google-c1"]);

  // A deletion that arrives while the account is being copied still wins.
  const copying = await db.connect();
  await copying.query("BEGIN");
  await copying.query("SELECT better_auth.copy_clerk_user('user_race', '', 'race@example.com', true, now(), now(), false, '{}')");
  const deleting = fromClerk("user.deleted", deletedUser("user_race"));
  await new Promise((done) => setTimeout(done, 500));
  await copying.query("COMMIT");
  copying.release();
  check("a deletion during a copy", [(await deleting).status, await copyOf("user_race")], [200, undefined]);
  check("two Clerk accounts are never joined", [(await fromClerk("user.created", clerkUser("user_clash", { email: "googler@example.com" }))).status, (await copyOf("user_google")).links], [503, ["google:google-9"]]);

  // Limits.
  const guesses = [];
  for (let guess = 0; guess < 4; guess++) guesses.push((await social("apple", appleToken({ sub: "apple-1" }, keys.stranger.privateKey), "203.0.113.9")).status);
  check("one connection cannot keep guessing", guesses, [401, 401, 401, 429]);

  // An outage must not look like being signed out.
  await rows("ALTER SCHEMA better_auth RENAME TO better_auth_away");
  check("an outage is not a sign-out", (await call("POST", "/api/mobile/collection-history", { token })).status, 503);
  check("Clerk is asked to send its message again", (await fromClerk("user.created", clerkUser("user_outage", { email: "outage@example.com" }))).status, 503);
  check("Clerk sign-ins carry on", (await call("POST", "/api/mobile/collection-history", { token: clerkToken("user_leaving_not") })).status === 401, false);
  await rows("ALTER SCHEMA better_auth_away RENAME TO better_auth");

  // A server that starts while Better Auth's database is away still serves everyone who does not use it.
  await stopServer();
  await startServer({ ...betterAuthSettings, DATABASE_URL: `postgresql://nobody@127.0.0.1:${await freePort()}/postgres` });
  const during = async (options: Parameters<typeof call>[2]) => (await call("POST", "/api/mobile/collection-history", options)).status;
  check("away: signed-out requests carry on", await during({}) === 503, false);
  check("away: Clerk sign-ins carry on", await during({ token: clerkToken("user_leaving_not") }) === 503, false);
  check("away: an expired Clerk sign-in is asked to sign in again", await during({ token: clerkToken("user_leaving_not", { age: 3600 }) }), 401);
  check("away: a Better Auth sign-in is told to try later", await during({ token }), 503);

  // Without its settings, Better Auth is off and Clerk works as before.
  await stopServer();
  await startServer(Object.fromEntries(Object.keys(betterAuthSettings).map((name) => [name, ""])));
  await rows("INSERT INTO users(id, is_pro) VALUES ('user_clerk', true)");
  const onClerk = () => clerkToken("user_clerk");
  check("off: Clerk still works", (await call("POST", "/api/mobile/collection-history", { token: onClerk() })).status, 400);
  check("off: a forged sign-in is still refused", (await call("POST", "/api/mobile/collection-history", { authorization: refused["forged Clerk"] })).status, 401);
  check("off: a Better Auth sign-in is refused", (await call("POST", "/api/mobile/collection-history", { token })).status, 401);
  check("off: the swap says so", (await call("POST", "/api/auth/swap", { token: onClerk() })).status, 503);
  check("off: Better Auth says so", (await social("apple", appleToken({ sub: "apple-1" }))).json?.error, "sign_in_unavailable");
  check("off: Clerk's messages are accepted", (await fromClerk("user.created", clerkUser("user_off", { email: "off@example.com" }))).status, 200);
  check("off: nobody is copied", await copyOf("user_off"), undefined);
  check("off: without Apple's key nothing is deleted by mistake", [(await call("POST", "/api/delete-account", { token: onClerk(), body: { appleCode: "code" } })).json?.error, await left("user_clerk")], ["apple_not_confirmed", "1"]);
  check("off: deleting an account still works", (await call("POST", "/api/delete-account", { token: onClerk() })).status, 200);
  check("off: it is deleted", [deletedFromClerk.at(-1), await left("user_clerk")], ["user_clerk", "0"]);

  check("nothing else was called", unexpected, []);
  console.log(`${checks} sign-in checks passed.`);
} catch (error) {
  console.error(log.slice(-6000));
  if (unexpected.length) console.error("Unexpected calls:", unexpected);
  throw error;
} finally {
  await stopServer();
  standIn.close();
  await db.end();
  run("pg_ctl", "-D", data, "-m", "immediate", "stop");
  rmSync(temp, { recursive: true, force: true });
}
process.exit();
