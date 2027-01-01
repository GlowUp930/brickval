import type { HistorySale } from "./collection-history";

// Same rules as the iPhone app's PortfolioHistoryBuilder.swift, so both show the same numbers.

const DAY = 86_400_000;
const startOfDay = (time: number) => Math.floor(time / DAY) * DAY;

export type SalesWindow = {
  start: number;
  end: number;
  points: { time: number; value: number }[];
  ticks: number[];
  timesSold: number;
  average: number | null;
  min: number | null;
  max: number | null;
};

export function salesWindow(sales: HistorySale[], days: number, now: number, country?: string): SalesWindow {
  const end = startOfDay(now);
  const start = end - days * DAY;
  const chosen = sales.filter(sale => !country || sale.seller_country_code === country);
  const prices = chosen.filter(sale => Date.parse(sale.date) >= start).map(sale => sale.price_usd);
  if (!prices.length) return { start, end, points: [], ticks: [], timesSold: 0, average: null, min: null, max: null };

  const daily = new Map<number, { total: number; quantity: number }>();
  for (const sale of chosen) {
    const time = startOfDay(Date.parse(sale.date));
    const day = daily.get(time) ?? { total: 0, quantity: 0 };
    daily.set(time, { total: day.total + sale.price_usd * sale.quantity, quantity: day.quantity + sale.quantity });
  }
  const observations = [...daily].map(([time, day]) => ({ time, value: day.total / day.quantity })).sort((a, b) => a.time - b.time);
  const points = observations.filter(point => point.time >= start);
  const earlier = observations.findLast(point => point.time < start);
  if (earlier && points[0].time !== start) points.unshift({ time: start, value: earlier.value });

  const values = points.map(point => point.value);
  const low = Math.min(...values);
  const high = Math.max(...values);
  const step = [10, 25, 50, 100, 200, 500].find(size => (high - low) / size <= 3) ?? 1000;
  const first = Math.floor(low / step) * step;
  const last = Math.max(first + step, Math.ceil(high / step) * step);
  return {
    start, end, points,
    ticks: Array.from({ length: Math.round((last - first) / step) + 1 }, (_, index) => first + index * step),
    timesSold: prices.length,
    average: prices.reduce((sum, price) => sum + price, 0) / prices.length,
    min: Math.min(...prices),
    max: Math.max(...prices),
  };
}

/** Monotone curve through every point, so the line never rises above or falls below a real price. */
export function smoothLine(points: [number, number][], segments: number): [number, number][] {
  const last = points.length - 1;
  if (last < 1) return [];
  const slope = points.slice(1).map(([x, y], i) => (y - points[i][1]) / (x - points[i][0]));
  const tangent = points.map((_, i) => {
    if (i === 0) return slope[0];
    if (i === last) return slope[last - 1];
    return slope[i - 1] * slope[i] <= 0 ? 0 : (2 * slope[i - 1] * slope[i]) / (slope[i - 1] + slope[i]);
  });
  let part = 0;
  return Array.from({ length: segments + 1 }, (_, index) => {
    const x = points[0][0] + ((points[last][0] - points[0][0]) * index) / segments;
    while (part < last - 1 && x > points[part + 1][0]) part++;
    const [x0, y0] = points[part];
    const [x1, y1] = points[part + 1];
    const width = x1 - x0;
    const t = (x - x0) / width;
    const t2 = t * t;
    const t3 = t2 * t;
    return [x, (2 * t3 - 3 * t2 + 1) * y0 + (t3 - 2 * t2 + t) * width * tangent[part] + (3 * t2 - 2 * t3) * y1 + (t3 - t2) * width * tangent[part + 1]];
  });
}
