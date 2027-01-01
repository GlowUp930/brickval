import { createHash, createHmac } from "node:crypto";
import { betterAuth } from "better-auth";
import { bearer } from "better-auth/plugins";
import { PostgresDialect } from "kysely";
import { Pool } from "pg";

// Supabase signs its database certificate itself, so Node does not trust it by default.
// Supabase Root 2021 CA, from https://supabase-downloads.s3-ap-southeast-1.amazonaws.com/prod/ssl/prod-ca-2021.crt
const SUPABASE_ROOT = `-----BEGIN CERTIFICATE-----
MIIDxDCCAqygAwIBAgIUbLxMod62P2ktCiAkxnKJwtE9VPYwDQYJKoZIhvcNAQEL
BQAwazELMAkGA1UEBhMCVVMxEDAOBgNVBAgMB0RlbHdhcmUxEzARBgNVBAcMCk5l
dyBDYXN0bGUxFTATBgNVBAoMDFN1cGFiYXNlIEluYzEeMBwGA1UEAwwVU3VwYWJh
c2UgUm9vdCAyMDIxIENBMB4XDTIxMDQyODEwNTY1M1oXDTMxMDQyNjEwNTY1M1ow
azELMAkGA1UEBhMCVVMxEDAOBgNVBAgMB0RlbHdhcmUxEzARBgNVBAcMCk5ldyBD
YXN0bGUxFTATBgNVBAoMDFN1cGFiYXNlIEluYzEeMBwGA1UEAwwVU3VwYWJhc2Ug
Um9vdCAyMDIxIENBMIIBIjANBgkqhkiG9w0BAQEFAAOCAQ8AMIIBCgKCAQEAqQXW
QyHOB+qR2GJobCq/CBmQ40G0oDmCC3mzVnn8sv4XNeWtE5XcEL0uVih7Jo4Dkx1Q
DmGHBH1zDfgs2qXiLb6xpw/CKQPypZW1JssOTMIfQppNQ87K75Ya0p25Y3ePS2t2
GtvHxNjUV6kjOZjEn2yWEcBdpOVCUYBVFBNMB4YBHkNRDa/+S4uywAoaTWnCJLUi
cvTlHmMw6xSQQn1UfRQHk50DMCEJ7Cy1RxrZJrkXXRP3LqQL2ijJ6F4yMfh+Gyb4
O4XajoVj/+R4GwywKYrrS8PrSNtwxr5StlQO8zIQUSMiq26wM8mgELFlS/32Uclt
NaQ1xBRizkzpZct9DwIDAQABo2AwXjALBgNVHQ8EBAMCAQYwHQYDVR0OBBYEFKjX
uXY32CztkhImng4yJNUtaUYsMB8GA1UdIwQYMBaAFKjXuXY32CztkhImng4yJNUt
aUYsMA8GA1UdEwEB/wQFMAMBAf8wDQYJKoZIhvcNAQELBQADggEBAB8spzNn+4VU
tVxbdMaX+39Z50sc7uATmus16jmmHjhIHz+l/9GlJ5KqAMOx26mPZgfzG7oneL2b
VW+WgYUkTT3XEPFWnTp2RJwQao8/tYPXWEJDc0WVQHrpmnWOFKU/d3MqBgBm5y+6
jB81TU/RG2rVerPDWP+1MMcNNy0491CTL5XQZ7JfDJJ9CCmXSdtTl4uUQnSuv/Qx
Cea13BX2ZgJc7Au30vihLhub52De4P/4gonKsNHYdbWjg7OWKwNv/zitGDVDB9Y2
CMTyZKG3XEu5Ghl1LEnI3QmEKsqaCLv12BnVjbkSeZsMnevJPs1Ye6TjjJwdik5P
o/bKiIz+Fq8=
-----END CERTIFICATE-----`;
const YEAR = 365 * 86_400;

const { BETTER_AUTH_SECRET: secret, BETTER_AUTH_URL: baseURL, DATABASE_URL: connectionString, GOOGLE_IOS_CLIENT_ID: googleClientID } = process.env;

export const openDatabase = (address: string, max: number) => new Pool({
  connectionString: address,
  max,
  // The default is to wait forever for a database that does not answer.
  connectionTimeoutMillis: 5000,
  ssl: /@(127\.0\.0\.1|localhost)[:/]/.test(address) ? undefined : { ca: SUPABASE_ROOT },
});

/** Where Better Auth keeps its accounts. Null until its settings are there. */
export const pool = secret && connectionString ? openDatabase(connectionString, 5) : null;
// Without a listener, a connection the database closes while it is idle would stop the server.
pool?.on("error", (error) => console.error("[auth] Idle database connection lost:", error.message));

/** Counts one request in the database. False once `limit` is used up. */
async function withinRateLimit(subject: string, limit: number, seconds: number): Promise<boolean> {
  // Addresses are stored scrambled.
  const key = `auth:${createHmac("sha256", secret!).update(subject).digest("hex")}`;
  const { rows } = await pool!.query("SELECT public.consume_service_rate_limit($1, $2, now(), $3) AS allowed", [key, limit, seconds]);
  return rows[0].allowed;
}

export async function isBeingDeleted(userID: string): Promise<boolean> {
  const { rowCount } = await pool!.query("SELECT 1 FROM public.account_deletion_requests WHERE user_hash = $1 AND expires_at > now()",
    [createHash("sha256").update(userID).digest("hex")]);
  return rowCount !== 0;
}

/** Better Auth. Null until its database and secret are set, and then only Clerk sign-ins work. */
export const auth = pool && betterAuth({
  baseURL,
  secret,
  database: { dialect: new PostgresDialect({ pool }), type: "postgres", schemaName: "better_auth" },
  session: { expiresIn: YEAR },
  socialProviders: {
    // The app signs in with Apple's and Google's signed tokens, made out to these IDs.
    apple: { clientId: "com.brickval.app" },
    ...(googleClientID ? { google: { clientId: googleClientID } } : {}),
  },
  plugins: [bearer()],
  rateLimit: {
    enabled: true,
    customStorage: {
      consume: async (key, { max, window }) => ({ allowed: await withinRateLimit(key, max, window), retryAfter: null }),
    },
  },
});

/** Removes the account's Better Auth sign-ins. Safe to repeat. */
export async function deleteBetterAuthUser(userID: string): Promise<void> {
  await pool?.query("SELECT better_auth.delete_user($1)", [userID]);
}

/** The account a Clerk sign-in now belongs to: its copy, or the one it was joined to. */
export async function accountForClerkUser(userID: string): Promise<{ id: string; email: string } | null> {
  const { rows } = await pool!.query(`SELECT id, email FROM better_auth."user" WHERE id = $1
    OR id IN (SELECT "userId" FROM better_auth.account WHERE "providerId" = 'clerk' AND "accountId" = $1)`, [userID]);
  return rows[0] ?? null;
}

/** Clerk accounts that were joined to this one, or the Apple accounts it signs in with. */
export async function linkedAccounts(userID: string, provider: "clerk" | "apple"): Promise<string[]> {
  if (!pool) return [];
  const { rows } = await pool.query(`SELECT "accountId" AS id FROM better_auth.account WHERE "providerId" = $2 AND "userId" = $1`, [userID, provider]);
  return rows.map(({ id }) => id);
}
