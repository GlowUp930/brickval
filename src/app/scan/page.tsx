import type { Metadata } from "next";
import Link from "next/link";
import { ScanExperience } from "@/components/scan/ScanExperience";
import {
  FaqList,
  MarketingCta,
  MarketingShell,
} from "@/components/marketing/MarketingChrome";
import { AppStoreBadge } from "@/components/home/AppStoreBadge";
import { JsonLd } from "@/components/seo/JsonLd";
import {
  faqJsonLd,
  jsonLdGraph,
  organizationJsonLd,
  pageMetadata,
  softwareApplicationJsonLd,
} from "@/lib/site";

const title = "LEGO Scanner: Scan Minifigures and Sets Online | BrickValue";
const description =
  "Use the BrickValue LEGO scanner and LEGO minifigure scanner in your browser. Photograph a minifigure or set box, or enter a set number, and check sold prices.";

const faqs = [
  {
    question: "What can the web scanner identify?",
    answer:
      "Photograph a minifigure to identify it, photograph a set box so BrickValue can read the set number, or type the set number yourself.",
  },
  {
    question: "Do I need the iPhone app to use the web scanner?",
    answer:
      "The web scanner is the browser version of BrickValue. Scanning uses the same Pro access as the iPhone app. If a scan needs Pro, the page says so and links to the App Store.",
  },
  {
    question: "Are the prices sold prices or asking prices?",
    answer:
      "BrickValue prefers completed BrickLink sales and labels the result as an average sold price. If there are no sales yet, it shows the average asking price and labels that separately.",
  },
];

export const metadata: Metadata = pageMetadata({
  title,
  description,
  path: "/scan",
});

export default function ScanPage() {
  return (
    <MarketingShell campaignPrefix="scanner">
      <JsonLd
        data={jsonLdGraph([
          softwareApplicationJsonLd(description),
          organizationJsonLd(),
          faqJsonLd(faqs),
        ])}
      />

      <section className="mx-auto grid max-w-[1240px] items-start gap-10 px-7 pt-6 pb-12 lg:grid-cols-[1.05fr_0.95fr]">
        <div className="flex flex-col gap-5">
          <h1 className="text-[clamp(36px,6vw,68px)] leading-[0.98] font-black tracking-[-0.045em] text-balance">
            LEGO scanner for minifigures and sets
          </h1>
          <p className="max-w-[34em] text-xl leading-normal text-[#55555d]">
            Scan a minifigure or a set box in the browser, then see estimated value from completed BrickLink sales.
          </p>
          <AppStoreBadge campaign="scanner-hero" />
          <p className="text-[15px] text-quiet">
            Prefer the iPhone camera? Get the BrickValue LEGO scanner app.
          </p>
        </div>
        <div className="rounded-[28px] border border-line bg-[#fafafa] px-5 py-8">
          <ScanExperience defaultMode="minifig" />
        </div>
      </section>

      <section className="mx-auto max-w-[1240px] px-7 pb-16">
        <div className="grid gap-8 lg:grid-cols-2">
          <div className="flex flex-col gap-4">
            <h2 className="text-[clamp(28px,4vw,42px)] leading-none font-black tracking-[-0.04em]">How to scan a minifigure</h2>
            <p className="text-[17px] leading-normal text-[#55555d]">
              Choose Minifigure, then take or upload a clear photo of one figure. A plain background and even light help. BrickValue identifies the minifigure and looks up recent market prices. If more than one figure could match, you can pick the right one.
            </p>
            <p className="text-[17px] leading-normal text-[#55555d]">
              This page is the working web scanner. For a longer guide to identifying minifigs, see the{" "}
              <Link href="/lego-minifigure-scanner" className="underline underline-offset-2">
                LEGO minifigure scanner
              </Link>{" "}
              page.
            </p>
          </div>
          <div className="flex flex-col gap-4">
            <h2 className="text-[clamp(28px,4vw,42px)] leading-none font-black tracking-[-0.04em]">How to scan a set</h2>
            <p className="text-[17px] leading-normal text-[#55555d]">
              Choose Set, then photograph the box so the set number is readable, or type the number from the box or instructions. BrickValue looks up new and used sold prices, with history when sales data is available.
            </p>
            <p className="text-[17px] leading-normal text-[#55555d]">
              After you know what you have, you can keep it in a collection in the iPhone app. Read more on the{" "}
              <Link href="/lego-collection-tracker" className="underline underline-offset-2">
                LEGO collection tracker
              </Link>{" "}
              page.
            </p>
          </div>
        </div>
        <p className="mt-10 max-w-[62em] text-[15px] leading-normal text-quiet">
          The term &apos;BrickLink&apos; is a trademark of the LEGO Group BrickLink. This application uses the BrickLink API but is not endorsed or certified by LEGO BrickLink, Inc.
        </p>
      </section>

      <FaqList faqs={faqs} />
      <MarketingCta heading="Scan on iPhone" campaign="scanner-footer" />
    </MarketingShell>
  );
}
