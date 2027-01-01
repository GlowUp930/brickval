import { auth as clerk } from "@clerk/nextjs/server";
import { headers } from "next/headers";
import { auth } from "./auth";

/** The account behind this request, signed in with Clerk or Better Auth. Null when signed out. Throws in an outage. */
export async function signedInUserID(): Promise<string | null> {
  const { userId } = await clerk();
  if (userId || !auth) return userId;
  // Only Better Auth's own tokens need its database. Clerk's have three parts, and signed-out requests have none.
  const requestHeaders = await headers();
  if (!/^Bearer [^\s.]+(\.[^\s.]+)?$/i.test(requestHeaders.get("authorization") ?? "")) return null;
  const session = await auth.api.getSession({ headers: requestHeaders });
  return session?.user.id ?? null;
}
