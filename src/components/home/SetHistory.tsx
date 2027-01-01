"use client";

import Image from "next/image";
import { useEffect, useMemo, useRef, useState, type KeyboardEvent, type PointerEvent } from "react";
import { salesWindow, smoothLine } from "@/lib/sales-history";
import { countryName, fullDate, shortDate, usd } from "./format";
import { tween } from "./tween";
import { PRICES_UNAVAILABLE, useHomePrices } from "./useHomePrices";

const PERIODS = [
  { days: 30, label: "1M", name: "Past month" },
  { days: 90, label: "3M", name: "Past 3 months" },
  { days: 180, label: "6M", name: "Past 6 months" },
];
const LINE_STEPS = 160;

type Drawing = { line: [number, number][]; average: number | null };

/** Moves the drawn line and price part of the way from one choice to the next. */
function blend(from: Drawing, to: Drawing, progress: number): Drawing {
  if (progress === 1) return to;
  const move = (a: number, b: number) => a + (b - a) * progress;
  return {
    line: from.line.length && to.line.length ? to.line.map(([x, y], i) => [move(from.line[i][0], x), move(from.line[i][1], y)]) : to.line,
    average: from.average !== null && to.average !== null ? move(from.average, to.average) : to.average,
  };
}

function Choices<T extends string | number>({ label, options, value, onChange }: {
  label: string;
  options: { value: T; label: string; name?: string }[];
  value: T;
  onChange: (value: T) => void;
}) {
  return (
    <div role="group" aria-label={label} className="grid flex-[1_1_200px] auto-cols-fr grid-flow-col gap-1.5 rounded-2xl bg-[#f1f1f4] p-1.5">
      {options.map(option => (
        <button key={option.value} type="button" aria-pressed={option.value === value} aria-label={option.name} onClick={() => onChange(option.value)} className={`home-press min-h-[46px] rounded-xl text-[17px] font-bold ${option.value === value ? "bg-ink text-white" : "text-[#3c3c43]"}`}>
          {option.label}
        </button>
      ))}
    </div>
  );
}

export function SetHistory() {
  const prices = useHomePrices();
  const [condition, setCondition] = useState<"new" | "used">("used");
  const [days, setDays] = useState(180);
  const [country, setCountry] = useState("");
  const [picked, setPicked] = useState<number | null>(null);

  const set = prices?.set;
  const loadedAt = prices?.loadedAt ?? 0;
  const view = useMemo(() => salesWindow((condition === "new" ? set?.new_sales : set?.used_sales) ?? [], days, loadedAt, country || undefined), [set, condition, days, loadedAt, country]);
  // Points as fractions of the plot, from its top left corner.
  const spots = useMemo(() => view.points.map(({ time, value }): [number, number] => {
    const low = view.ticks[0];
    const high = view.ticks[view.ticks.length - 1];
    return [(time - view.start) / (view.end - view.start), (high - value) / (high - low)];
  }), [view]);
  const target = useMemo((): Drawing => ({ line: smoothLine(spots, LINE_STEPS), average: view.average }), [spots, view]);

  const drawn = useRef<Drawing>(target);
  const [drawing, setDrawing] = useState<Drawing>(target);
  const [settled, setSettled] = useState(true);
  useEffect(() => {
    const from = drawn.current;
    return tween(480, progress => {
      drawn.current = blend(from, target, progress);
      setDrawing(drawn.current);
      setSettled(progress === 1);
    });
  }, [target]);

  const countries = useMemo(() => [...new Set([...(set?.new_sales ?? []), ...(set?.used_sales ?? [])].flatMap(sale => sale.seller_country_code ?? []))]
    .sort((a, b) => countryName(a).localeCompare(countryName(b))), [set]);

  function change(update: () => void) {
    setPicked(null);
    update();
  }

  function pickNearest(event: PointerEvent<HTMLDivElement>) {
    if (!spots.length) return;
    const plot = event.currentTarget.getBoundingClientRect();
    const x = (event.clientX - plot.left) / plot.width;
    setPicked(spots.reduce((nearest, [spot], index) => Math.abs(spot - x) < Math.abs(spots[nearest][0] - x) ? index : nearest, 0));
  }

  function pickWithKeys(event: KeyboardEvent) {
    const move = event.key === "ArrowLeft" || event.key === "ArrowDown" ? -1 : event.key === "ArrowRight" || event.key === "ArrowUp" ? 1 : 0;
    if (!move || !spots.length) return;
    event.preventDefault();
    setPicked(current => Math.max(0, Math.min(spots.length - 1, (current ?? spots.length) + move)));
  }

  const index = Math.min(picked ?? Infinity, spots.length - 1);
  const point = view.points[index];
  const spot = spots[index];
  const period = PERIODS.find(option => option.days === days)!;
  const path = drawing.line.map(([x, y], i) => `${i ? "L" : "M"}${(x * 100).toFixed(2)} ${(y * 100).toFixed(2)}`).join("");
  const message = prices === undefined ? null : !set ? PRICES_UNAVAILABLE : !view.timesSold ? `No sales${country ? ` from ${countryName(country)}` : ""} in this period.` : null;

  return (
    <div className="flex w-full max-w-[600px] flex-col gap-5 justify-self-center rounded-[34px] border border-line bg-white p-[clamp(20px,2.2vw,30px)] shadow-[0_40px_80px_-56px_rgba(0,0,0,.4)]">
      <div className="flex flex-wrap items-center gap-x-6 gap-y-3.5">
        <div className="flex flex-[1_1_210px] items-center gap-4">
          <Image src="/home/eiffel-tower.webp" alt="LEGO Eiffel Tower set" width={124} height={258} unoptimized className="h-[86px] w-[66px] object-contain" />
          <div>
            <h3 className="text-2xl font-extrabold tracking-[-0.02em]">Eiffel Tower</h3>
            <p className="text-quiet">Set 10307</p>
          </div>
        </div>
        <Choices label="Condition" value={condition} onChange={value => change(() => setCondition(value))} options={[{ value: "new", label: "New" }, { value: "used", label: "Used" }]} />
      </div>

      <div>
        <p className="flex items-center gap-2 font-bold">
          <svg width="18" height="18" viewBox="0 0 18 18" aria-hidden="true"><circle cx="9" cy="9" r="9" className="fill-sold" /><path d="M5 9.3l2.7 2.7L13 6.6" fill="none" stroke="#fff" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round" /></svg>
          Average sold price
        </p>
        <div className="mt-1.5 flex flex-wrap items-baseline gap-x-3.5 gap-y-1">
          <span aria-hidden="true" className={`text-[clamp(44px,4.4vw,58px)] leading-none font-black tracking-[-0.045em] tabular-nums ${prices === undefined ? "animate-pulse rounded-xl bg-[#ececf0] text-transparent" : ""}`}>
            {prices === undefined ? "$000.00" : !set ? "Not available" : drawing.average === null ? "No sales" : usd(drawing.average)}
          </span>
          <span className="font-semibold text-quiet">{period.name} on BrickLink</span>
        </div>
        <p className="sr-only" aria-live="polite">
          {view.average === null ? "" : `${condition === "new" ? "New" : "Used"}, ${period.name.toLowerCase()}: ${usd(view.average)} average from ${view.timesSold} sales.`}
        </p>
      </div>

      <div>
        <div className="relative h-[210px]">
          {view.ticks.map((tick, i) => {
            const top = `calc(8px + (100% - 16px) * ${1 - i / (view.ticks.length - 1)})`;
            return (
              <div key={tick} style={{ top }} className="absolute inset-x-0 flex -translate-y-1/2 items-center gap-2 text-[13px] font-semibold text-[#6b6b74]" aria-hidden="true">
                <span className="h-px flex-1 bg-[#ececf0]" />
                <span className="w-11 text-right">${tick.toLocaleString("en-US")}</span>
              </div>
            );
          })}
          <div
            {...(spots.length ? { role: "slider", tabIndex: 0, "aria-label": "Sold price by date", "aria-valuemin": 0, "aria-valuemax": spots.length - 1, "aria-valuenow": index, "aria-valuetext": `${usd(point.value)}, ${fullDate(point.time)}` } : {})}
            onPointerMove={pickNearest}
            onPointerDown={pickNearest}
            onPointerLeave={() => setPicked(null)}
            onBlur={() => setPicked(null)}
            onKeyDown={pickWithKeys}
            className="absolute inset-y-2 right-[52px] left-0 cursor-crosshair touch-pan-y rounded-[10px]"
          >
            {path && (
              <svg viewBox="0 0 100 100" preserveAspectRatio="none" className="absolute inset-0 h-full w-full overflow-visible" aria-hidden="true">
                <path d={`${path}L${drawing.line[LINE_STEPS][0] * 100} 100L${drawing.line[0][0] * 100} 100Z`} className="fill-sold/10" />
                <path d={path} fill="none" strokeWidth="2.6" strokeLinecap="round" strokeLinejoin="round" vectorEffect="non-scaling-stroke" className="stroke-sold" />
              </svg>
            )}
            {spot && settled && (
              <>
                {picked !== null && <span style={{ left: `${spot[0] * 100}%` }} className="absolute inset-y-0 w-px -translate-x-1/2 bg-ink/35" />}
                <span style={{ left: `${spot[0] * 100}%`, top: `${spot[1] * 100}%` }} className="absolute size-3.5 -translate-1/2 rounded-full border-[2.5px] border-white bg-sold" />
                {picked !== null && (
                  <span
                    style={{ left: `clamp(56px, ${spot[0] * 100}%, calc(100% - 28px))`, top: spot[1] < 0.42 ? `calc(${spot[1] * 100}% + 14px)` : 0 }}
                    className="pointer-events-none absolute -translate-x-1/2 rounded-xl bg-ink px-3.5 py-2 text-center text-[17px] leading-tight font-extrabold whitespace-nowrap text-white tabular-nums"
                  >
                    {usd(point.value)}
                    <span className="block text-[13px] font-medium text-[#d5d5db]">{shortDate(point.time)} {new Date(point.time).getUTCFullYear()}</span>
                  </span>
                )}
              </>
            )}
          </div>
          {prices === undefined && <div className="absolute inset-0 animate-pulse rounded-2xl bg-[#f1f1f4]" />}
          {message && <p role="status" className="absolute inset-0 grid place-items-center px-6 text-center text-[17px] font-semibold text-quiet">{message}</p>}
        </div>
        <div className="flex justify-between pt-2.5 pr-[52px] text-[13px] font-semibold text-[#6b6b74]">
          {prices ? [view.start, (view.start + view.end) / 2, view.end].map(time => <span key={time}>{shortDate(time)}</span>) : <span>&nbsp;</span>}
        </div>
      </div>

      <div className="flex">
        <Choices label="Period" value={days} onChange={value => change(() => setDays(value))} options={PERIODS.map(option => ({ value: option.days, label: option.label, name: option.name }))} />
      </div>

      <div className="flex flex-wrap items-center justify-between gap-3.5">
        <label htmlFor="seller-country" className="font-bold">Seller country</label>
        <select id="seller-country" value={country} disabled={!countries.length} onChange={event => { const next = event.target.value; change(() => setCountry(next)); }} className="min-h-[46px] appearance-none rounded-xl border border-[#c9c9d1] bg-white bg-[url(/home/chevron.svg)] bg-[position:right_14px_center] bg-no-repeat pr-10 pl-3.5 font-semibold">
          <option value="">All regions</option>
          {countries.map(code => <option key={code} value={code}>{countryName(code)}</option>)}
        </select>
      </div>

      <dl className="grid grid-cols-3 gap-2.5 border-t border-[#e6e6eb] pt-[18px]">
        {[["Times sold", set ? view.timesSold : "–"], ["Min price", view.min === null ? "–" : usd(view.min)], ["Max price", view.max === null ? "–" : usd(view.max)]].map(([name, value]) => (
          <div key={name}>
            <dt className="text-sm font-semibold text-quiet">{name}</dt>
            <dd className="text-[19px] font-extrabold tracking-[-0.02em] tabular-nums">{value}</dd>
          </div>
        ))}
      </dl>
    </div>
  );
}
