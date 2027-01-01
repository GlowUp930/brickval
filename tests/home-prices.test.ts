import assert from "node:assert/strict";
import test from "node:test";
import type { BrickLinkPriceGuide } from "../src/lib/bricklink";
import { HOME_FIGURES, loadHomePrices } from "../src/lib/home-prices";

const now = new Date("2026-12-29T04:00:00Z");
const guide = (qty_avg_price: string, price_detail: BrickLinkPriceGuide["price_detail"] = [], currency_code = "USD"): BrickLinkPriceGuide => ({
  item: { no: "x", type: "SET" }, new_or_used: "U", currency_code, min_price: "1", max_price: "1", avg_price: "1", qty_avg_price, unit_quantity: 1, total_quantity: 1, price_detail,
});
const sold = (sold_new: BrickLinkPriceGuide | null, sold_used: BrickLinkPriceGuide | null) => ({ sold_new, sold_used });
const row = { quantity: 1, unit_price: "550.00", date_ordered: "2026-12-27T00:00:00Z", seller_country_code: "US", buyer_country_code: "FR" };

test("figures keep photo order in whole cents and the set keeps only public sale fields", async () => {
  const result = await loadHomePrices(async (type, id) => type === "set"
    ? sold(guide("1"), guide("1", [row]))
    : sold(null, guide(`${HOME_FIGURES.indexOf(id) + 1}.2351`)), now);
  assert.deepEqual(result.lot, [124, 224, 324, 424, 524, 624]);
  assert.deepEqual(result.set, { new_sales: [], used_sales: [{ date: "2026-12-27T00:00:00.000Z", price_usd: 550, quantity: 1, seller_country_code: "US" }] });
  assert.equal(result.fetched_at, now.toISOString());
});

test("one figure without a sold price hides the lot total, not the set", async () => {
  const result = await loadHomePrices(async (type, id) => type === "set"
    ? sold(guide("1", [row]), guide("1", [row]))
    : sold(null, id === HOME_FIGURES[2] ? guide("0.0000") : guide("10")), now);
  assert.equal(result.lot, null);
  assert.equal(result.set?.new_sales.length, 1);
});

test("a failed or non-USD set answer is missing, never an empty history", async () => {
  const figure = sold(null, guide("10"));
  const failed = await loadHomePrices(async type => { if (type === "set") throw new Error("down"); return figure; }, now);
  assert.equal(failed.set, null);
  assert.equal(failed.lot?.length, 6);
  assert.equal((await loadHomePrices(async type => type === "set" ? sold(null, guide("1", [row])) : figure, now)).set, null);
  assert.equal((await loadHomePrices(async type => type === "set" ? sold(guide("1", [row], "EUR"), guide("1", [row])) : figure, now)).set, null);
});
