"use client";

import Image from "next/image";
import { fullDate, usd } from "@/components/home/format";
import { PRICES_UNAVAILABLE, useHomePrices } from "@/components/home/useHomePrices";
import { LOT_FIGURES } from "@/lib/lot-figures";
import { salesWindow } from "@/lib/sales-history";
import { FigurePhoto } from "./FigurePhoto";

/** What the six figures in the homepage photo sell for. `collection` adds one set and the total. */
export function LotPrices({ collection = false }: { collection?: boolean }) {
  const prices = useHomePrices();
  const set = prices?.set ? salesWindow(prices.set.used_sales, 180, prices.loadedAt).average : null;
  const lot = prices?.lot?.map(cents => cents / 100);
  const total = lot && set !== null ? [...lot, set].reduce((sum, price) => sum + price, 0) : null;
  const missing = prices !== undefined && (!lot || (collection && set === null));

  const cell = (price: number | null | undefined) => prices === undefined
    ? <span className="inline-block h-6 w-16 animate-pulse rounded-lg bg-[var(--surface)] align-middle" />
    : price == null ? "–" : usd(price);

  return (
    <div className="w-full rounded-3xl border border-[var(--border)] bg-[var(--surface-2)] p-5 sm:p-7">
      {collection && (
        <div className="border-b border-[var(--border)] pb-5">
          <p className="font-semibold text-[var(--muted-strong)]">Collection value</p>
          <p className="mt-1 font-display text-5xl font-extrabold tracking-tight text-sold tabular-nums">{cell(total)}</p>
        </div>
      )}
      <table className="w-full">
        <caption className="sr-only">Average sold prices for six used LEGO minifigures{collection ? " and one used set" : ""}, in US dollars</caption>
        <thead className="sr-only"><tr><th scope="col">Item</th><th scope="col">Average sold price</th></tr></thead>
        <tbody>
          {LOT_FIGURES.map(({ id, name }, index) => (
            <Row key={id} name={name} number={id} price={cell(lot?.[index])}>
              <FigurePhoto index={index} alt="" className="w-10 rounded-lg" />
            </Row>
          ))}
          {collection && (
            <Row name="Eiffel Tower" number="Set 10307" price={cell(set)}>
              <Image src="/home/eiffel-tower.webp" alt="" width={124} height={258} unoptimized className="h-[58px] w-10 object-contain mix-blend-multiply" />
            </Row>
          )}
        </tbody>
      </table>
      <p role={missing ? "alert" : undefined} className="border-t border-[var(--border)] pt-4 text-sm leading-6 text-[var(--muted-strong)]">
        {missing ? PRICES_UNAVAILABLE : `Average BrickLink sold prices for similar used ${collection ? "items" : "figures"}, USD${prices ? `, ${fullDate(Date.parse(prices.fetched_at))}` : ""}.`}
      </p>
    </div>
  );
}

function Row({ name, number, price, children }: { name: string; number: string; price: React.ReactNode; children: React.ReactNode }) {
  return (
    <tr className="border-t border-[var(--border)] first:border-t-0">
      <th scope="row" className="py-2.5 text-left font-normal">
        <span className="flex items-center gap-4">
          <span aria-hidden="true" className="flex shrink-0">{children}</span>
          <span><span className="block text-lg leading-6 font-extrabold">{name}</span><span className="block text-sm text-[var(--muted-strong)]">{number}</span></span>
        </span>
      </th>
      <td className="py-2.5 pl-4 text-right text-xl font-extrabold text-sold tabular-nums">{price}</td>
    </tr>
  );
}
