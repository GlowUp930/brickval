import { scanRequestAccess } from "@/lib/scan-request-access";
import { NextRequest, NextResponse } from "next/server";

import { reportBulkScanError } from "@/lib/backend-error-reporting";
import { identityOnlyMinifigLookupPayload, sanitizeMinifigNumber } from "@/lib/minifig-lookup";
import { lookupBulkMinifigures } from "@/lib/bulk-minifig-lookup";
import { verifyBulkScanSession } from "@/lib/bulk-scan-session";
import { BULK_SCAN_RATE_LIMIT, bulkScanRateLimitKey } from "@/lib/bulk-recovery-rate-limit";
import { BrickognizeUnavailableError, identifyNonSet } from "@/lib/brickognize";
import { authorizeBulkScan, consumeFeatureUsage } from "@/lib/scan-gate";
import { supabase } from "@/lib/supabase";

const MAX_REGION_CROP_BYTES = 500 * 1024;

export async function POST(req: NextRequest) {
  const startedAt = performance.now();
  const accessRequest = await scanRequestAccess(req);
  if (accessRequest instanceof NextResponse) return accessRequest;
  const { userId } = accessRequest;

  let formData: FormData;
  try {
    formData = await req.formData();
  } catch (error) {
    await reportBulkScanError(error, requestErrorContext(req, 400, "camera", null));
    return NextResponse.json({ error: "invalid_form_data", message: "The figure crop could not be read." }, { status: 400 });
  }

  const image = formData.get("image");
  const sessionToken = String(formData.get("sessionToken") ?? "");
  const regionId = String(formData.get("regionId") ?? "").trim();
  if (!(image instanceof File) || image.type !== "image/jpeg" || image.size > MAX_REGION_CROP_BYTES || !regionId) {
    await reportBulkScanError(
      new Error("The figure crop failed validation."),
      requestErrorContext(req, 400, "camera", null),
    );
    return NextResponse.json({ error: "invalid_region", message: "A valid minifigure crop is required." }, { status: 400 });
  }

  const claims = verifyBulkScanSession(sessionToken, userId, regionId);
  if (!claims) {
    return NextResponse.json({ error: "session_expired", message: "This scan session expired. Please retake the photo." }, { status: 401 });
  }

  const { data: withinRateLimit, error: rateLimitError } = await supabase.rpc("consume_service_rate_limit", {
    p_key: bulkScanRateLimitKey(sessionToken),
    p_limit: BULK_SCAN_RATE_LIMIT.maxCalls,
    p_now: new Date().toISOString(),
    p_window_seconds: BULK_SCAN_RATE_LIMIT.windowSeconds,
  });
  if (rateLimitError || withinRateLimit !== true) {
    if (rateLimitError) {
      await reportBulkScanError(rateLimitError, requestErrorContext(req, 503, claims.scanSource, claims.regionIds.length));
    }
    return NextResponse.json({ error: "rate_limited", message: "This scan is processing too quickly. Please try again shortly." }, { status: 429 });
  }

  try {
    const recognitionStart = performance.now();
    const response = await identifyNonSet(image, {
      skipRecovery: true,
      throwOnFailure: true,
      timeoutMilliseconds: 8_000,
    });
    const recognitionMs = Math.round(performance.now() - recognitionStart);
    const detections = response.detections
      .filter((detection) => detection.item_type === "minifig")
      .slice(0, 1);
    // Confidence and margin are properties of the image, independent of market coverage.
    const ranked = detections.flatMap((detection) => [
      { id: detection.id, score: detection.score },
      ...(detection.alternatives ?? []),
    ])
      .map(({ id, score }) => ({ id: sanitizeMinifigNumber(id), score }))
      .filter((candidate): candidate is { id: string; score: number } => !!candidate.id && Number.isFinite(candidate.score))
      .sort((a, b) => b.score - a.score)
      .filter((candidate, index, all) => all.findIndex((item) => item.id === candidate.id) === index)
      .slice(0, 3);

    const topScore = ranked[0]?.score ?? 0;
    const runnerUpScore = ranked[1]?.score ?? null;
    const accepted = Boolean(
      ranked[0]
      && topScore >= Number(process.env.BRICKVALUE_BULK_AUTO_ACCEPT_SCORE ?? "0.80")
      && (runnerUpScore === null || topScore - runnerUpScore >= Number(process.env.BRICKVALUE_BULK_AUTO_ACCEPT_MARGIN ?? "0.08"))
    );
    // New clients enrich alternatives on demand when the collector opens review.
    const deferAlternatives = formData.get("priceAlternatives") === "on_review";
    const pricingStart = performance.now();
    const candidates = await Promise.all(ranked.map(async (candidate, index) => {
      if (deferAlternatives && index > 0) {
        return { ...candidate, result: identityOnlyMinifigLookupPayload(candidate.id) };
      }
      try {
        const [row] = await lookupBulkMinifigures([candidate.id]);
        if (row?.result) return { ...candidate, result: row.result };
      } catch (error) {
        await reportBulkScanError(error, requestErrorContext(req, 502, claims.scanSource, claims.regionIds.length));
      }
      return { ...candidate, result: identityOnlyMinifigLookupPayload(candidate.id) };
    }));

    const pricingMs = Math.round(performance.now() - pricingStart);
    let usage: Awaited<ReturnType<typeof consumeFeatureUsage>>["usage"] | undefined;
    if (candidates.length && userId) {
      const gate = await authorizeBulkScan(userId, sessionToken, claims.expiresAt);
      if (!gate.allowed) {
        return NextResponse.json({
          error: "paywall", feature: "bulk_scan",
          message: "Your free bulk scan has been used. Upgrade to BrickValue Pro for unlimited bulk scans.",
          usage: gate.usage,
        }, { status: 402 });
      }
      usage = gate.usage;
    }

    const totalMs = Math.round(performance.now() - startedAt);
    return NextResponse.json({
      regionId,
      status: accepted ? "matched" : candidates.length ? "review" : "unresolved",
      candidates,
      usage,
      timings: { identification_ms: recognitionMs, pricing_ms: pricingMs, total_ms: totalMs },
    }, { headers: {
      "Server-Timing": `total;dur=${totalMs}, recognition;dur=${recognitionMs}, pricing;dur=${pricingMs}`,
    } });
  } catch (error) {
    if (error instanceof BrickognizeUnavailableError) {
      if (error.throttled) {
        return NextResponse.json({ error: "rate_limited", message: "Too many requests. Please try again shortly." }, { status: 429 });
      }
      await reportBulkScanError(error, requestErrorContext(req, 502, claims.scanSource, claims.regionIds.length));
      return NextResponse.json({ error: "upstream", message: "Recognition is temporarily unavailable." }, { status: 502 });
    }
    await reportBulkScanError(error, requestErrorContext(req, 502, claims.scanSource, claims.regionIds.length));
    console.error("[bulk-scan-identify-region] Failed:", error);
    return NextResponse.json({ error: "upstream", message: "Could not identify that figure." }, { status: 502 });
  }
}

function requestErrorContext(
  request: NextRequest,
  statusCode: number,
  scanSource: "camera" | "photoLibrary",
  regionCount: number | null,
) {
  return {
    endpoint: "/api/minifig/bulk-scan/identify-region",
    statusCode,
    scanSource,
    regionCount,
    appPlatform: request.headers.get("x-brickvalue-platform"),
    appVersion: request.headers.get("x-brickvalue-app-version"),
    appBuild: request.headers.get("x-brickvalue-app-build"),
  };
}
