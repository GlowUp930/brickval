"use client";

import Image from "next/image";
import { useEffect, useState } from "react";
import { LOT_GUESSES, lotReply } from "@/lib/lot-guess";
import { AppStoreBadge } from "./AppStoreBadge";
import { fullDate, usd } from "./format";
import { prefersCalm, tween } from "./tween";
import { PRICES_UNAVAILABLE, useHomePrices } from "./useHomePrices";

// Top left corner of each figure in the photo, in the same order as the prices.
const SPOTS = [[1.8, 3.5], [35.5, 3.5], [69.2, 3.5], [1.8, 52.5], [35.5, 52.5], [69.2, 52.5]];

export function LotGuess() {
  const prices = useHomePrices();
  const lot = prices?.lot;
  const [guess, setGuess] = useState<number | null>(null);
  const [priced, setPriced] = useState(0);
  const [total, setTotal] = useState(0);
  const [finished, setFinished] = useState(false);

  useEffect(() => {
    if (guess === null || !lot) return;
    const calm = prefersCalm();
    let stopCounting = () => {};
    const timers = lot.map((cents, index) => setTimeout(() => {
      const before = lot.slice(0, index).reduce((sum, value) => sum + value, 0);
      stopCounting();
      stopCounting = tween(320, progress => setTotal(Math.round(before + cents * progress)));
      setPriced(index + 1);
    }, calm ? 0 : 1430 + index * 430));
    timers.push(setTimeout(() => setFinished(true), calm ? 0 : 4280));
    return () => { timers.forEach(clearTimeout); stopCounting(); };
  }, [guess, lot]);

  const unavailable = guess !== null && prices !== undefined && !lot;
  const scanning = guess !== null && !finished && !unavailable;
  const best = lot ? Math.max(...lot) : 0;

  function reset() {
    setGuess(null);
    setPriced(0);
    setTotal(0);
    setFinished(false);
  }

  return (
    <>
      <div className="flex w-full max-w-[540px] flex-col gap-3 justify-self-center min-[821px]:col-start-2 min-[821px]:row-span-3 min-[821px]:row-start-1 min-[821px]:gap-[18px]">
        <div className="flex items-baseline gap-3.5 self-center rounded-full border border-line bg-[#f5f5f7] px-[22px] py-2 min-[821px]:px-[30px] min-[821px]:py-3">
          <span className="font-semibold text-quiet">Lot value</span>
          <span className="text-[32px] font-extrabold tracking-[-0.03em] text-sold tabular-nums">{usd(total / 100)}</span>
        </div>
        <div className="relative aspect-square w-full overflow-hidden rounded-[34px] bg-[#c79a63] shadow-[0_40px_80px_-40px_rgba(60,38,10,.5)]">
          <Image src="/home/lot.webp" alt="Six minifigures laid out in a wooden tray" fill preload unoptimized className="object-cover" />
          {scanning && priced === 0 && (
            <div className="home-beam absolute inset-0" aria-hidden="true">
              <div className="h-[14%] border-b-[3px] border-white bg-linear-to-b from-[#61ffb5]/0 to-[#61ffb5]/50" />
            </div>
          )}
          {SPOTS.map(([left, top], index) => {
            const done = index < priced && lot;
            const winner = finished && lot?.[index] === best;
            const frame = winner ? "border-[#ffc952]" : done ? "border-[#61ffb5]" : scanning ? "border-white/55 bg-black/35" : "border-transparent";
            return (
              <div key={index} style={{ left: `${left}%`, top: `${top}%` }} className={`absolute h-[42%] w-[29%] rounded-[18px] border-[3px] transition-colors duration-300 ${frame}`}>
                {done && (
                  <div className={`home-pop absolute inset-x-1.5 bottom-1.5 rounded-xl px-1 py-[7px] text-center text-[clamp(15px,1.5vw,20px)] leading-tight font-extrabold tabular-nums ${winner ? "bg-[#ffc952] text-[#1a1304]" : "bg-ink text-[#61ffb5]"}`}>
                    {usd(lot[index] / 100)}
                  </div>
                )}
              </div>
            );
          })}
        </div>
        <p className="text-center text-sm leading-normal text-quiet">
          Average BrickLink sold prices for similar used figures, USD{prices?.lot ? `, ${fullDate(Date.parse(prices.fetched_at))}` : ""}.
        </p>
      </div>

      <div className="min-h-[210px] min-[821px]:col-start-1 min-[821px]:row-start-2">
        {guess === null && (
          <div className="grid grid-cols-3 gap-2 min-[821px]:max-w-[420px] min-[821px]:grid-cols-1 min-[821px]:gap-3">
            {LOT_GUESSES.map((label, index) => (
              <button key={label} type="button" onClick={() => setGuess(index)} className="home-press min-h-[62px] rounded-[18px] bg-ink px-1.5 text-[clamp(16px,1.4vw,19px)] font-bold text-white">
                {label}
              </button>
            ))}
          </div>
        )}
        {scanning && (
          <div className="flex max-w-[420px] flex-col gap-4 pt-2">
            <p className="text-[22px] font-bold" aria-live="polite">Checking figure {Math.max(1, priced)} of 6</p>
            <div className="h-2 overflow-hidden rounded-lg bg-[#ececf0]">
              <div style={{ transform: `scaleX(${priced / 6})` }} className="h-full origin-left rounded-lg bg-sold transition-transform duration-400" />
            </div>
          </div>
        )}
        {unavailable && (
          <div className="flex max-w-[420px] flex-col items-start gap-3 pt-2">
            <p className="text-[22px] leading-snug font-bold" role="alert">{PRICES_UNAVAILABLE}</p>
          </div>
        )}
        {finished && lot && guess !== null && (
          <div className="home-rise flex flex-col gap-5">
            <p className="text-[32px] leading-[1.12] font-extrabold tracking-[-0.03em]" aria-live="polite">
              {lotReply(lot.reduce((sum, cents) => sum + cents, 0), guess)}
            </p>
            <div className="flex flex-wrap items-center gap-x-[22px] gap-y-3">
              <div className="min-[821px]:hidden"><AppStoreBadge campaign="home-hero" /></div>
              <button type="button" onClick={reset} className="home-press min-h-12 text-[17px] font-bold underline underline-offset-4">Guess again</button>
            </div>
            <p className="text-[#55555d]">Now try it on your own figures.</p>
          </div>
        )}
      </div>
    </>
  );
}
