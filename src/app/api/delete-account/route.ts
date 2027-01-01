import { createHash } from "node:crypto";
import { NextResponse } from "next/server";
import { clerkClient } from "@clerk/nextjs/server";
import { cancelApplePermission } from "@/lib/apple-permission";
import { deleteBetterAuthUser, linkedAccounts } from "@/lib/auth";
import { signedInUserID } from "@/lib/signed-in-user";
import { getSupabase } from "@/lib/supabase";

/**
 * Self-service account deletion endpoint — required for Google Play Store
 * compliance. Deletes the user's Supabase row, then their Clerk account, then their
 * Better Auth account. `appleCode` in the body also cancels Apple's permission; the
 * website and older versions of the app send none.
 */
export async function POST(request: Request) {
  try {
    const userId = await signedInUserID();
    if (!userId) {
      return NextResponse.json({ error: "authentication_required", message: "Sign in to delete your account." }, { status: 401 });
    }
    const appleCode = (await request.json().catch(() => null))?.appleCode;
    if (typeof appleCode === "string") {
      const appleIDs = await linkedAccounts(userId, "apple");
      // First, so that the person can choose what to do if Apple does not confirm.
      try { await cancelApplePermission(appleCode, appleIDs); } catch (error) {
        console.error("[delete-account] Apple's permission was not cancelled:", error);
        return NextResponse.json({ error: "apple_not_confirmed", message: "Apple did not confirm. Your account was not deleted." }, { status: 502 });
      }
    }
    const supabase = getSupabase();
    const client = await clerkClient();
    const userIds = [...await linkedAccounts(userId, "clerk"), userId];
    for (const id of userIds) {
      // The database deletion and security receipt are one durable transaction.
      // If Clerk fails, the still-authenticated user can retry this same endpoint.
      const { error } = await supabase.rpc("stage_account_deletion", { p_user_id: id });
      if (error) throw error;
      try { await client.users.deleteUser(id); } catch (error) {
        if ((error as { status?: number }).status !== 404) throw error;
      }
    }
    // Last, so that someone signed in with Better Auth can still retry. Clerk's webhook
    // repeats this step for someone signed in with Clerk.
    await deleteBetterAuthUser(userId);
    const { error: completionError } = await supabase.from("account_deletion_requests")
      .update({ completed: true }).eq("user_hash", createHash("sha256").update(userId).digest("hex"));
    // Identity and user data are already deleted. A receipt bookkeeping failure
    // must not report that the account still exists; the signed webhook retries it.
    if (completionError) console.warn("[delete-account] Completion receipt update deferred to webhook");
    return NextResponse.json({ ok: true });
  } catch {
    return NextResponse.json({ error: "account_deletion_failed",
      message: "Account deletion could not be completed. Please retry from Manage Account." }, { status: 503 });
  }
}
