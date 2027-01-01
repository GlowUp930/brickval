import assert from "node:assert/strict";
import test from "node:test";
import type { HistorySale } from "../src/lib/collection-history";
import { salesWindow, smoothLine } from "../src/lib/sales-history";

const DAY = 86_400_000;
const now = Date.parse("2026-12-29T15:30:00Z");
const today = Date.parse("2026-12-29T00:00:00Z");
const sale = (date: string, price_usd: number, quantity = 1, seller_country_code?: string): HistorySale => ({ date, price_usd, quantity, seller_country_code });

test("a window starts N days before the start of today in UTC", () => {
  const result = salesWindow([
    sale("2026-11-28T23:59:59Z", 10),
    sale("2026-11-29T00:00:00Z", 20),
    sale("2026-12-29T09:00:00Z", 30),
  ], 30, now);
  assert.equal(result.start, today - 30 * DAY);
  assert.equal(result.end, today);
  assert.equal(result.timesSold, 2);
  assert.equal(result.min, 20);
  assert.equal(result.max, 30);
});

test("the average counts each sale once, while a chart point weighs quantity", () => {
  const result = salesWindow([sale("2026-12-10T01:00:00Z", 100, 3), sale("2026-12-10T20:00:00Z", 200, 1)], 30, now);
  assert.equal(result.average, 150);
  assert.deepEqual(result.points, [{ time: Date.parse("2026-12-10T00:00:00Z"), value: 125 }]);
});

test("the last earlier price is carried to the start of the window but not counted as a sale", () => {
  const result = salesWindow([sale("2026-06-01T00:00:00Z", 90), sale("2026-10-01T00:00:00Z", 100), sale("2026-12-20T00:00:00Z", 140)], 30, now);
  assert.deepEqual(result.points, [
    { time: today - 30 * DAY, value: 100 },
    { time: Date.parse("2026-12-20T00:00:00Z"), value: 140 },
  ]);
  assert.equal(result.timesSold, 1);
  assert.equal(result.average, 140);
});

test("a sale on the first day of the window is not doubled by an earlier one", () => {
  const result = salesWindow([sale("2026-10-01T00:00:00Z", 100), sale("2026-11-29T05:00:00Z", 120)], 30, now);
  assert.deepEqual(result.points.map(point => point.value), [120]);
});

test("a seller country keeps only that country's sales", () => {
  const sales = [sale("2026-12-10T00:00:00Z", 100, 1, "US"), sale("2026-12-11T00:00:00Z", 300, 1, "DE"), sale("2026-12-12T00:00:00Z", 500)];
  assert.equal(salesWindow(sales, 30, now).timesSold, 3);
  assert.equal(salesWindow(sales, 30, now, "DE").average, 300);
});

test("a window without sales is empty even when older sales exist", () => {
  const result = salesWindow([sale("2026-01-01T00:00:00Z", 100)], 180, now);
  assert.deepEqual(result.points, []);
  assert.equal(result.timesSold, 0);
  assert.equal(result.average, null);
  assert.equal(result.min, null);
  assert.equal(result.max, null);
  assert.deepEqual(result.ticks, []);
});

test("the price scale uses round steps that contain every point", () => {
  assert.deepEqual(salesWindow([sale("2026-12-01T00:00:00Z", 369.99), sale("2026-12-20T00:00:00Z", 560.65)], 30, now).ticks, [300, 400, 500, 600]);
  assert.deepEqual(salesWindow([sale("2026-12-01T00:00:00Z", 550)], 30, now).ticks, [550, 560]);
});

test("the smoothed line meets every point and never passes the highest or lowest price", () => {
  const points: [number, number][] = [[0, 100], [0.2, 500], [0.25, 490], [0.6, 500], [1, 120]];
  const line = smoothLine(points, 200);
  assert.deepEqual(line[0], [0, 100]);
  assert.ok(Math.abs(line.at(-1)![1] - 120) < 1e-6);
  assert.ok(line.every(([, y]) => y >= 100 - 1e-6 && y <= 500 + 1e-6));
  for (const [x, y] of points) assert.ok(Math.abs(line.reduce((a, b) => Math.abs(b[0] - x) < Math.abs(a[0] - x) ? b : a)[1] - y) < 12);
});

test("fewer than two points draw no line", () => {
  assert.deepEqual(smoothLine([[0.5, 100]], 10), []);
});
