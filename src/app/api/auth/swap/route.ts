import { auth as clerk } from "@clerk/nextjs/server";
import { NextResponse } from "next/server";
import { accountForClerkUser, auth, isBeingDeleted } from "@/lib/auth";

/** Swaps a Clerk sign-in for a Better Auth one on the same account. If it fails, the app stays on Clerk and tries again later. */
export async function POST() {
  try {
    const { userId } = await clerk();
    if (!userId) return NextResponse.json({ error: "unauthorized", message: "Your session expired. Please sign in again." }, { status: 401 });
    if (!auth) throw new Error("Better Auth is not set up");
    const user = await accountForClerkUser(userId);
    if (!user || await isBeingDeleted(userId) || await isBeingDeleted(user.id)) {
      return NextResponse.json({ error: "account_not_ready", message: "This account has not moved yet. You are still signed in." }, { status: 409 });
    }
    const { token } = await (await auth.$context).internalAdapter.createSession(user.id);
    return NextResponse.json({ token, user }, { headers: { "Cache-Control": "private, no-store" } });
  } catch (error) {
    console.error("[auth] Sign-in swap failed:", error);
    return NextResponse.json({ error: "sign_in_unavailable", message: "Sign-in is temporarily unavailable. You are still signed in." }, { status: 503 });
  }
}
