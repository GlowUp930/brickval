import { after } from "next/server";
import { getCached, setCached } from "./cache";

const API_BASE = "https://brickset.com/api/v3.asmx";
const CACHE_TTL_HOURS = 24;
// Brickset normally answers in 1 to 1.5 seconds. Past this limit the price is
// shown without the RRP, while the request itself carries on in the background.
const REPLY_WAIT_MS = 2_500;
const REQUEST_TIMEOUT_MS = 20_000;

function getApiKey(): string {
  const key = process.env.BRICKSET_API_KEY;
  if (!key) throw new Error("[brickset] Missing env var: BRICKSET_API_KEY");
  return key;
}

/**
 * Returns the US RRP (retailPrice) for a LEGO set from Brickset.
 * Returns null if the set is not found or has no US price.
 * Throws if Brickset fails or is too slow. A slow answer is still cached for
 * the next lookup under `brickset_rrp:{setNumber}` for 24 hours.
 */
export async function getBricksetRrp(setNumber: string): Promise<number | null> {
  const cacheKey = `brickset_rrp:${setNumber}`;

  const cached = await getCached<{ rrp_usd: number | null }>(cacheKey);
  if (cached !== null) return cached.rrp_usd;

  const request = fetchRrp(setNumber, cacheKey);
  after(request.catch((err) => console.warn("[brickset] Failed to fetch RRP:", err)));

  return Promise.race([
    request,
    new Promise<never>((_, reject) => {
      setTimeout(() => reject(new Error("[brickset] No answer in time")), REPLY_WAIT_MS);
    }),
  ]);
}

async function fetchRrp(setNumber: string, cacheKey: string): Promise<number | null> {
  const apiKey = getApiKey();
  const params = JSON.stringify({ setNumber: `${setNumber}-1`, pageSize: 1 });
  const url = `${API_BASE}/getSets?apiKey=${encodeURIComponent(apiKey)}&userHash=&params=${encodeURIComponent(params)}`;

  const res = await fetch(url, { signal: AbortSignal.timeout(REQUEST_TIMEOUT_MS), next: { revalidate: 0 } });
  if (!res.ok) throw new Error(`HTTP ${res.status} for set ${setNumber}`);

  const json = await res.json();
  const set = json?.sets?.[0];
  const raw: unknown = set?.LEGOCom?.US?.retailPrice;
  const rrp_usd = typeof raw === "number" && raw > 0 ? raw : null;

  await setCached(cacheKey, { rrp_usd }, CACHE_TTL_HOURS);
  return rrp_usd;
}
