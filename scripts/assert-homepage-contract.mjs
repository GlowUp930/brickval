import { readFileSync } from "node:fs";
import { join } from "node:path";

const page = readFileSync(join(process.cwd(), "src/app/page.tsx"), "utf8");

const required = [
  "<LotGuess />",
  "<DemoVideo />",
  "<SetHistory />",
  "<LatestSales />",
  "<AppStoreBadge />",
  "TinyLaunch",
  "Uneed",
  "Brickset",
  // Required by the BrickLink API terms.
  "This application uses the BrickLink API but is not endorsed or certified by LEGO BrickLink, Inc.",
];

const forbidden = [
  "MobileHome",
  "localStorage.getItem",
  'router.replace("/onboarding")',
  "Powered by BrickLink",
  "21 June 2026",
];

const failures = [
  ...required.filter(marker => !page.includes(marker)).map(marker => `src/app/page.tsx is missing: ${marker}`),
  ...forbidden.filter(marker => page.includes(marker)).map(marker => `src/app/page.tsx must not contain: ${marker}`),
];

if (failures.length > 0) {
  console.error("Homepage contract failed. This prevents publishing the wrong web homepage.");
  for (const failure of failures) console.error(`- ${failure}`);
  process.exit(1);
}

console.log("Homepage contract passed.");
