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

const title = "LEGO Minifigure Scanner & Identifier: Scan Minifigs, Check Value";
const description =
  "Scan a minifigure or its box to identify it and see average sold prices from completed BrickLink sales.";

const faqs = [
  {
    question: "Can this LEGO minifigure scanner identify a figure from a photo?",
    answer:
      "Yes. Upload or take a photo of the minifigure. BrickValue identifies the figure, then looks up recent prices. A sharp photo of one figure on a plain background works best.",
  },
  {
    question: "Can I scan a minifigure box or blind bag?",
    answer:
      "A photo of a sealed bag often cannot show which figure is inside. Scan the figure itself after you open it, or use a clear photo of the printed figure on the box or bag when that artwork is visible.",
  },
  {
    question: "What price does the identifier show?",
    answer:
      "BrickValue shows an average sold price from completed BrickLink sales when those sales exist. If there are no sales yet, it shows an average asking price and labels it as an asking price.",
  },
  {
    question: "Is there a LEGO minifigure scanner app as well as this web page?",
    answer:
      "Yes. BrickValue on iPhone scans minifigures with the camera, including more than one figure in a photo, and can save them to a collection on the device.",
  },
];

export const metadata: Metadata = pageMetadata({
  title,
  description,
  path: "/lego-minifigure-scanner",
});

export default function MinifigureScannerPage() {
  return (
    <MarketingShell campaignPrefix="minifig">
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
            LEGO minifigure scanner with real sold prices
          </h1>
          <p className="max-w-[34em] text-xl leading-normal text-[#55555d]">
            Identify a minifigure from a photo and check what similar figures sold for on BrickLink.
          </p>
          <AppStoreBadge campaign="minifig-hero" />
        </div>
        <div className="rounded-[28px] border border-line bg-[#fafafa] px-5 py-8">
          <ScanExperience defaultMode="minifig" />
        </div>
      </section>

      <article className="mx-auto flex max-w-[820px] flex-col gap-6 px-7 pb-16 text-[17px] leading-normal text-[#55555d]">
        <h2 className="home-heading text-ink">Identify a minifigure, then check the sold price</h2>
        <p>
          A LEGO minifigure scanner is useful when the figure is in your hand and the name is not. Themes reuse similar torsos, heads, and legs, so two figures can look close until you match the print. BrickValue is a LEGO minifigure identifier: you photograph the figure, the scanner proposes a match, and you see market prices for that item.
        </p>
        <p>
          The price that matters is what buyers actually paid. BrickValue looks up completed BrickLink sales and shows the average sold price when those sales exist. New and used figures often sell for different amounts, so the result keeps those conditions apart. If a figure has not sold recently, the page shows the average asking price and labels it, so you do not mix asking prices with sold prices.
        </p>
        <h2 className="home-heading text-ink">How to scan a minifigure</h2>
        <p>
          Use the scanner on this page, or open the same tool at the{" "}
          <Link href="/scan" className="underline underline-offset-2">web scanner</Link>.
          Choose Minifigure. Place one figure on a plain surface, fill most of the frame, and avoid heavy shadows across the torso print. Take the photo or upload one from your library.
        </p>
        <p>
          If the first match looks wrong, retake the photo from a straighter angle. Side prints, back prints, and accessories can change which figure it is. When BrickValue finds more than one likely match, you can pick the figure that matches what you see.
        </p>
        <h2 className="home-heading text-ink">Boxes, bags, and lots</h2>
        <p>
          People often search for a LEGO minifigures scanner after opening a Collectible Minifigure box or a mixed lot. The reliable scan is the figure itself. Sealed packaging hides the contents. If the box shows a clear picture of the figure, a photo of that artwork can help, but a photo of the actual minifigure is the better check.
        </p>
        <p>
          For a pile of figures, the iPhone app can scan more than one minifigure in a single photo, then show a price on each match. That is the faster path when you are sorting a collection rather than checking one figure at a desk.
        </p>
        <h2 className="home-heading text-ink">What you can do after the scan</h2>
        <p>
          Once the figure is identified, look at recent completed sales, the average, and the range. A figure that sells often is easier to price than one with only a few sales. Seller country can also change the picture, and BrickValue can filter history by country in the app.
        </p>
        <p>
          If you collect rather than sell, save the figure to your collection on the iPhone. The{" "}
          <Link href="/lego-collection-tracker" className="underline underline-offset-2">
            LEGO collection tracker
          </Link>{" "}
          keeps sets and minifigures on the device and totals the estimated value. Collections do not sync to the cloud.
        </p>
        <h2 className="home-heading text-ink">Sets are a different scan</h2>
        <p>
          Minifigures are identified from the figure. Sets are identified from the set number. In the iPhone app you enter that number. On the web scanner you can type it or photograph the box so the number can be read. After the set is identified, BrickValue shows new and used sold prices and up to 6 months of history.
        </p>
        <p>
          BrickValue is free to download on iPhone, with Pro in-app purchases. Scanning that needs Pro will say so. Market data is in USD. Prices are estimates from marketplace sales, not a formal appraisal, and they can change as new sales are recorded.
        </p>
        <p>
          The term &apos;BrickLink&apos; is a trademark of the LEGO Group BrickLink. This application uses the BrickLink API but is not endorsed or certified by LEGO BrickLink, Inc.
        </p>
      </article>

      <FaqList faqs={faqs} />
      <MarketingCta heading="Scan minifigures on iPhone" campaign="minifig-footer" />
    </MarketingShell>
  );
}
