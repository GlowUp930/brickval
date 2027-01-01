import { createHash, createHmac } from "node:crypto";
import { NextResponse } from "next/server";
import { verifiedSubscriptionID } from "./apple-purchase";
import { clientAddress } from "./client-address";
import { getMonetizationPolicy } from "./monetization-policy";
import { getMonetizationStatus, reconcileDeniedProStatus } from "./scan-gate";
import { signedInUserID } from "./signed-in-user";
import { supabase } from "./supabase";

/** One server boundary for every provider-backed scan path, including legacy clients. */
export async function scanRequestAccess(request: Request, purpose: "scan" | "history" = "scan"): Promise<{ userId: string } | NextResponse> {
  try {
    const accountID = await signedInUserID();
    // Without an account, the app sends Apple's signed purchase as "StoreKit <record>".
    const authorization = request.headers.get("authorization");
    const subscription = !accountID && authorization?.startsWith("StoreKit ")
      ? verifiedSubscriptionID(authorization.slice("StoreKit ".length)) : null;
    if (!accountID && !subscription && authorization !== null) {
      return NextResponse.json({ error: "unauthorized", message: "Your session expired. Please sign in again." }, { status: 401 });
    }
    let userId = subscription ? `apple:${subscription}` : accountID;
    const verifyPro = subscription ? async () => true : undefined;
    const guest = !userId;
    if (guest) {
      const address = clientAddress(request);
      const secret = process.env.BRICKVALUE_RECOVERY_SECRET ?? process.env.SUPABASE_SERVICE_ROLE_KEY;
      if (!address || !secret) throw new Error("Trusted guest identity unavailable");
      userId = `guest:${createHmac("sha256", secret).update(address).digest("hex")}`;
    }
    const region = /\/(identify-region|recover)$/.test(new URL(request.url).pathname);
    const scope = purpose === "history" ? "history" : region ? "regions" : "primary";
    const requiresPro = getMonetizationPolicy().version >= 7;
    const rateLimited = () => NextResponse.json({
      error: "rate_limited",
      message: purpose === "history" ? "Price history is refreshing too often. Please try again in a minute." : "Your scan allowance is temporarily exhausted. Please try again later.",
    }, { status: 429 });
    const denied = (usage: Awaited<ReturnType<typeof getMonetizationStatus>>["usage"]) => NextResponse.json({
      error: "paywall", message: "Subscribe to BrickValue Pro to continue.",
      feature: purpose === "history" ? "market_history" : "single_scan", usage,
    }, { status: 402 });
    if (requiresPro && userId && !guest) {
      const claim = () => supabase.rpc("authorize_pro_request", { p_user_id: userId, p_scope: scope });
      let decision = await claim();
      // Older databases can use the original checks until the migration lands.
      // An outage or ambiguous response must never retry a possible debit.
      if (decision.error?.code !== "PGRST202") {
        if (!decision.error && decision.data === "inactive") {
          const status = await reconcileDeniedProStatus(userId, await getMonetizationStatus(userId), verifyPro);
          if (!status.usage.isPro) return denied(status.usage);
          // Inactive requests do not consume budget. Recheck after reconciliation.
          decision = await claim();
        }
        if (decision.error) throw decision.error;
        if (decision.data === "allowed") return { userId };
        if (decision.data === "limited") return rateLimited();
        throw new Error("Unable to authorize subscriber request");
      }
    }
    const [{ data: deleting, error: deletionError }, { data: account, error: accountError }] = await Promise.all([
      supabase.from("account_deletion_requests")
        .select("user_hash").eq("user_hash", createHash("sha256").update(userId!).digest("hex"))
        .gt("expires_at", new Date().toISOString()).maybeSingle(),
      supabase.from("users").select("is_pro").eq("id", userId!).maybeSingle(),
    ]);
    if (deletionError) throw deletionError;
    if (deleting) throw new Error("Account deletion is pending");
    if (accountError) throw accountError;
    let isPro = account?.is_pro === true;
    if (!isPro && (requiresPro || subscription)) {
      const status = await reconcileDeniedProStatus(userId!, await getMonetizationStatus(userId!), verifyPro);
      isPro = status.usage.isPro;
      if (requiresPro && !isPro) return denied(status.usage);
    }
    const limited = !isPro;
    const { data, error } = await supabase.rpc("consume_service_rate_limit", {
      p_key: purpose === "history" ? `history-requests:${userId}` : `scan-requests:${region ? "regions" : "primary"}:${userId}`,
      p_limit: purpose === "history" ? 6 : limited ? (region ? 180 : 12) : (region ? 600 : 120),
      p_now: new Date().toISOString(), p_window_seconds: purpose === "history" ? 60 : limited ? 86400 : 60,
    });
    if (error) throw error;
    if (data !== true) return rateLimited();
    if (!account) {
      const { error: userError } = await supabase.from("users").upsert({
        id: userId!, ...(guest ? { bulk_intro_grandfathered: true } : {}),
      }, { onConflict: "id", ignoreDuplicates: true });
      if (userError) throw userError;
    }
    return { userId: userId! };
  } catch {
    return NextResponse.json({ error: "access_unavailable", message: "Your scan access could not be checked. Please try again shortly." }, { status: 503 });
  }
}
