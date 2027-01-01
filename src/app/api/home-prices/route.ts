import { NextResponse } from "next/server";
import { fetchCollectionSoldGuides } from "@/lib/bricklink";
import { getCached, setCached } from "@/lib/cache";
import { loadHomePrices, type HomePrices } from "@/lib/home-prices";

export const dynamic = "force-dynamic";
export const maxDuration = 60;

const CACHE_KEY = "home-prices:v1";
const isComplete = (prices: HomePrices) => Boolean(prices.lot && prices.set);

/** Public homepage example. It takes no input, so visitors can't use it to look up anything else. */
export async function GET() {
  let prices = await getCached<HomePrices>(CACHE_KEY);
  if (!prices) {
    prices = await loadHomePrices(fetchCollectionSoldGuides, new Date());
    // BrickLink allows data up to 24 hours old: 23 hours here plus 1 hour at the CDN.
    // An incomplete answer is kept briefly so an outage can't use up the daily request limit.
    await setCached(CACHE_KEY, prices, isComplete(prices) ? 23 : 0.5);
  }
  return NextResponse.json(prices, {
    headers: { "Cache-Control": `public, max-age=0, s-maxage=${isComplete(prices) ? 3600 : 600}` },
  });
}
