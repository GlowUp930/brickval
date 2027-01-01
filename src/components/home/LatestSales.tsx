"use client";

import { useState } from "react";
import { salesWindow } from "@/lib/sales-history";
import { countryName, fullDate, shortDate, usd } from "./format";
import { PRICES_UNAVAILABLE, useHomePrices } from "./useHomePrices";

export function LatestSales() {
  const prices = useHomePrices();
  const [showAll, setShowAll] = useState(false);
  const set = prices?.set;
  const start = prices ? salesWindow([], 180, prices.loadedAt).start : 0;
  const sales = set
    ? [...set.new_sales.map(sale => ({ ...sale, condition: "New" })), ...set.used_sales.map(sale => ({ ...sale, condition: "Used" }))]
      .map(sale => ({ ...sale, time: Date.parse(sale.date) }))
      .filter(sale => sale.time >= start)
      .sort((a, b) => b.time - a.time)
    : [];

  return (
    <div className="w-full max-w-[600px] justify-self-center">
      <div className="flex flex-wrap items-baseline justify-between gap-x-4 gap-y-0.5 pb-3.5">
        <h3 className="text-xl font-extrabold">Completed BrickLink sales</h3>
        <p className="text-[15px] font-semibold text-quiet">Eiffel Tower, set 10307, USD</p>
      </div>
      {prices === undefined && Array.from({ length: 5 }, (_, row) => (
        <div key={row} className="border-t border-[#e6e6eb] py-[15px]"><div className="h-[50px] animate-pulse rounded-xl bg-[#f1f1f4]" /></div>
      ))}
      {prices !== undefined && !sales.length && (
        <p role="status" className="border-t border-[#e6e6eb] py-10 text-center text-[17px] font-semibold text-quiet">{set ? "No sales in the past 6 months." : PRICES_UNAVAILABLE}</p>
      )}
      <ul>
        {(showAll ? sales : sales.slice(0, 5)).map((sale, index) => (
          <li key={index} className="flex items-center justify-between gap-4 border-t border-[#e6e6eb] py-[15px]">
            <div>
              <p className="text-[17px] leading-normal font-bold">{sale.condition}{sale.quantity > 1 ? `, ${sale.quantity} sold` : ""}</p>
              <p className="text-[15px] leading-normal text-quiet">
                {shortDate(sale.time)} {new Date(sale.time).getUTCFullYear()}{sale.seller_country_code ? `, ${countryName(sale.seller_country_code)} seller` : ""}
              </p>
            </div>
            <p className="text-[23px] font-extrabold tracking-[-0.03em] tabular-nums">{usd(sale.price_usd)}</p>
          </li>
        ))}
      </ul>
      {prices && set && (
        <div className="flex flex-wrap items-center justify-between gap-x-5 gap-y-3 border-t border-[#e6e6eb] pt-[18px]">
          {sales.length > 5 && (
            <button type="button" aria-expanded={showAll} onClick={() => setShowAll(!showAll)} className="home-press min-h-[50px] rounded-full border border-[#c9c9d1] px-6 text-[17px] font-bold">
              {showAll ? "Show fewer" : `Show all ${sales.length} sales`}
            </button>
          )}
          <p className="text-[15px] text-quiet">Updated {fullDate(Date.parse(prices.fetched_at))}</p>
        </div>
      )}
    </div>
  );
}
