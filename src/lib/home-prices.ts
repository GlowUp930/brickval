import type { BrickLinkPriceGuide } from "./bricklink";
import { historySales, type HistorySale } from "./collection-history";
import { LOT_FIGURES } from "./lot-figures";

export type HomePrices = {
  fetched_at: string;
  /** Average used sold price of each figure in the hero photo, in US cents. */
  lot: number[] | null;
  set: { new_sales: HistorySale[]; used_sales: HistorySale[] } | null;
};

type SoldGuides = { sold_new: BrickLinkPriceGuide | null; sold_used: BrickLinkPriceGuide | null };

export const HOME_SET = "10307";
/** Same photo and order as the app's lot demo (OnboardingView.swift). */
export const HOME_FIGURES = LOT_FIGURES.map(figure => figure.id);

export async function loadHomePrices(
  loadSold: (type: "set" | "minifig", id: string) => Promise<SoldGuides>,
  now: Date,
): Promise<HomePrices> {
  const [set, ...figures] = await Promise.all([
    loadSold("set", HOME_SET).catch(() => null),
    ...HOME_FIGURES.map(id => loadSold("minifig", id).catch(() => null)),
  ]);
  const lot = figures.map(figure => figure?.sold_used?.currency_code === "USD" ? Math.round(Number(figure.sold_used.qty_avg_price) * 100) : 0);
  const hasSet = set?.sold_new?.currency_code === "USD" && set.sold_used?.currency_code === "USD";
  return {
    fetched_at: now.toISOString(),
    lot: lot.every(cents => cents > 0) ? lot : null,
    set: hasSet ? { new_sales: historySales(set.sold_new, now), used_sales: historySales(set.sold_used, now) } : null,
  };
}
