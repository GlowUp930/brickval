import type { Metadata } from "next";
import Link from "next/link";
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

const title = "LEGO Collection Tracker with Values | BrickValue";
const description =
  "Scan your sets and minifigures, keep them in a collection and see the total estimated value.";

const faqs = [
  {
    question: "Does the LEGO collection tracker sync across devices?",
    answer:
      "No. BrickValue stores the collection on the device. You can export a local copy from the app. It does not keep a cloud copy of your collection.",
  },
  {
    question: "How does a set or minifigure get into the collection?",
    answer:
      "Scan a minifigure with the camera, or add a set by entering its set number. After BrickValue identifies the item and loads prices, you can save it to the collection.",
  },
  {
    question: "What value does the tracker show?",
    answer:
      "Collection value uses BrickValue’s estimated market prices, based first on completed BrickLink sales. If an item has no sales yet, the estimate uses asking prices and that source is labelled.",
  },
  {
    question: "Is the collection tracker free?",
    answer:
      "BrickValue is free to download on iPhone, with Pro in-app purchases. Collection size and other Pro features follow the current in-app offer.",
  },
];

export const metadata: Metadata = pageMetadata({
  title,
  description,
  path: "/lego-collection-tracker",
});

export default function CollectionTrackerPage() {
  return (
    <MarketingShell campaignPrefix="collection">
      <JsonLd
        data={jsonLdGraph([
          softwareApplicationJsonLd(description),
          organizationJsonLd(),
          faqJsonLd(faqs),
        ])}
      />

      <section className="mx-auto flex max-w-[1240px] flex-col gap-6 px-7 pt-6 pb-12">
        <h1 className="max-w-[16em] text-[clamp(36px,6vw,68px)] leading-[0.98] font-black tracking-[-0.045em] text-balance">
          Track your LEGO collection and its value
        </h1>
        <p className="max-w-[36em] text-xl leading-normal text-[#55555d]">
          Scan sets and minifigures, keep them in a collection on your iPhone, and see the total estimated value.
        </p>
        <AppStoreBadge campaign="collection-hero" />
      </section>

      <article className="mx-auto flex max-w-[820px] flex-col gap-6 px-7 pb-16 text-[17px] leading-normal text-[#55555d]">
        <h2 className="home-heading text-ink">A LEGO collection app built around scanning</h2>
        <p>
          A LEGO collection tracker is only useful if adding an item is faster than looking it up by hand. BrickValue is a LEGO collector app for iPhone: scan a minifigure, or enter a set number, check the estimated value, and save the item to the collection on the phone.
        </p>
        <p>
          The collection is a list of what you own, with the latest estimated prices BrickValue has for those items. The total is an estimate of collection value, not a promise of what a buyer will pay tomorrow. Prices move as new completed sales are recorded.
        </p>
        <h2 className="home-heading text-ink">Add minifigures from a photo</h2>
        <p>
          Minifigures are the hard part of most collections. Boxes get thrown away, and many figures have no number printed on them. In BrickValue you photograph the figure. The app identifies it, shows new and used prices when that data exists, and lets you save it.
        </p>
        <p>
          When you have a group of figures on the table, bulk scan can pick up more than one minifigure in a single photo. You review the matches before they go into the collection, so a wrong identification does not quietly change the total.
        </p>
        <p>
          You can try a single-figure scan on the{" "}
          <Link href="/lego-minifigure-scanner" className="underline underline-offset-2">
            LEGO minifigure scanner
          </Link>{" "}
          page, or open the{" "}
          <Link href="/scan" className="underline underline-offset-2">web scanner</Link>.
        </p>
        <h2 className="home-heading text-ink">Add sets by number</h2>
        <p>
          Sets are added by set number in the iPhone app. The number is on the box and in the instructions. After lookup, BrickValue shows new and used sold prices, up to 6 months of history, and seller-country filters. That same record can sit in the collection next to your minifigures.
        </p>
        <p>
          If you still have the box and you are on the website, the web scanner can also read the set number from a photo of the box. The collection itself lives in the iPhone app.
        </p>
        <h2 className="home-heading text-ink">See the collection total, with honest prices</h2>
        <p>
          Each saved item carries an estimated value from marketplace data. BrickValue prefers completed BrickLink sales and describes that figure as an average sold price. When there are no sales yet, it uses the average asking price and labels it. The two are never mixed into one unlabeled number.
        </p>
        <p>
          Market data stays in USD. If you display another currency, the app converts for display and shows the currency code. If no rate is available, it falls back to USD and says so.
        </p>
        <h2 className="home-heading text-ink">The collection stays on your device</h2>
        <p>
          BrickValue keeps the collection on the iPhone. It does not present the collection as a cloud locker, and it does not sync your list between devices on its own. If you want a copy outside the app, export the collection as a local file.
        </p>
        <p>
          That matters if you share a phone, sell the device, or delete the app. Export first if you need the list. Account deletion is separate from an App Store subscription: deleting the account does not by itself cancel Pro, which you manage in Apple ID settings.
        </p>
        <h2 className="home-heading text-ink">Who this tracker is for</h2>
        <p>
          Collectors use it to see what a shelf is worth after a scan, not to replace a spreadsheet they already trust. Buyers use it after a lot purchase, once each figure is identified. Sellers use it to check sold prices before listing, then keep the rest of the collection intact.
        </p>
        <p>
          BrickValue is a LEGO collection app with scanning and sold prices. It is free to download, with Pro in-app purchases. It is not affiliated with the LEGO Group.
        </p>
        <p>
          The term &apos;BrickLink&apos; is a trademark of the LEGO Group BrickLink. This application uses the BrickLink API but is not endorsed or certified by LEGO BrickLink, Inc.
        </p>
      </article>

      <FaqList faqs={faqs} />
      <MarketingCta heading="Track it on iPhone" campaign="collection-footer" />
    </MarketingShell>
  );
}
