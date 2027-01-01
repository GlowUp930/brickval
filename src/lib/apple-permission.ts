import { createSign } from "node:crypto";

const TEAM_ID = "4CQHLZBSU7";
const CLIENT_ID = "com.brickval.app";

/** Proves to Apple that a request comes from us. Signed with the Sign in with Apple key. */
function clientSecret(): string {
  const { APPLE_KEY_ID: kid, APPLE_PRIVATE_KEY: key } = process.env;
  if (!kid || !key) throw new Error("The Sign in with Apple key is not set up");
  const iat = Math.floor(Date.now() / 1000);
  const body = [{ alg: "ES256", kid }, { iss: TEAM_ID, sub: CLIENT_ID, aud: "https://appleid.apple.com", iat, exp: iat + 300 }]
    .map((part) => Buffer.from(JSON.stringify(part)).toString("base64url")).join(".");
  return `${body}.${createSign("sha256").update(body).sign({ key: key.replace(/\\n/g, "\n"), dsaEncoding: "ieee-p1363" }, "base64url")}`;
}

async function post(path: "token" | "revoke", fields: Record<string, string>): Promise<Response> {
  const response = await fetch(`https://appleid.apple.com/auth/${path}`, {
    method: "POST",
    body: new URLSearchParams({ client_id: CLIENT_ID, client_secret: clientSecret(), ...fields }),
    signal: AbortSignal.timeout(10_000),
  });
  if (!response.ok) throw new Error(`Apple answered ${response.status} to /auth/${path}: ${(await response.text()).slice(0, 200)}`);
  return response;
}

/**
 * Cancels BrickValue's permission to use someone's Apple account, which Apple asks for when an account is deleted.
 * `code` comes from Apple's sheet in the app. It works once, for five minutes. Throws if nothing was cancelled.
 */
export async function cancelApplePermission(code: string, appleIDs: string[]): Promise<void> {
  const { id_token, refresh_token } = await (await post("token", { grant_type: "authorization_code", code })).json();
  // It came straight from Apple, so its signature needs no check.
  const { sub } = JSON.parse(Buffer.from(id_token.split(".")[1], "base64url").toString());
  if (!appleIDs.includes(sub)) throw new Error("The code belongs to another Apple account");
  await post("revoke", { token: refresh_token, token_type_hint: "refresh_token" });
}
