"use client";

import { useEffect, useState } from "react";
import type { HomePrices } from "@/lib/home-prices";

type LoadedPrices = HomePrices & { loadedAt: number };

export const PRICES_UNAVAILABLE = "Prices aren't loading right now. Please try again in a few minutes.";

// One request shared by every part of the page.
let request: Promise<LoadedPrices | null> | undefined;

async function load(): Promise<LoadedPrices | null> {
  try {
    const response = await fetch("/api/home-prices");
    if (!response.ok) throw new Error(`status ${response.status}`);
    return { ...(await response.json() as HomePrices), loadedAt: Date.now() };
  } catch {
    request = undefined;
    return null;
  }
}

/** `undefined` while loading, `null` when prices can't be loaded. */
export function useHomePrices() {
  const [prices, setPrices] = useState<LoadedPrices | null>();
  useEffect(() => {
    let active = true;
    request ??= load();
    void request.then(result => { if (active) setPrices(result); });
    return () => { active = false; };
  }, []);
  return prices;
}
