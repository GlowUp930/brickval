import { isIP } from "node:net";

/** The caller's internet address, or null when nothing trustworthy says what it is. */
export function clientAddress(request: Request): string | null {
  // Vercel overwrites this header. Never trust client forwarding headers on
  // arbitrary production hosts. Local development shares one test identity.
  const address = process.env.VERCEL === "1"
    ? request.headers.get("x-forwarded-for")?.trim()
    : process.env.NODE_ENV !== "production" ? "127.0.0.1" : null;
  return address && isIP(address) ? address : null;
}
