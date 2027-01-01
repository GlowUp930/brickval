import type { Metadata } from "next";
import { Figtree } from "next/font/google";
import Image from "next/image";
import Link from "next/link";
import { BrandMark } from "@/components/BrandMark";
import { AppStoreBadge } from "@/components/home/AppStoreBadge";
import { DemoVideo } from "@/components/home/DemoVideo";
import { LatestSales } from "@/components/home/LatestSales";
import { LotGuess } from "@/components/home/LotGuess";
import { SetHistory } from "@/components/home/SetHistory";
import { FaqList } from "@/components/marketing/MarketingChrome";
import { JsonLd } from "@/components/seo/JsonLd";
import {
  HOME_DESCRIPTION,
  HOME_TITLE,
  appStoreUrl,
  faqJsonLd,
  jsonLdGraph,
  organizationJsonLd,
  pageMetadata,
  softwareApplicationJsonLd,
} from "@/lib/site";

const figtree = Figtree({ variable: "--font-display", subsets: ["latin"], display: "swap" });

export const metadata: Metadata = pageMetadata({
  title: HOME_TITLE,
  description: HOME_DESCRIPTION,
  path: "/",
});

const faqs = [
  {
    question: "Can BrickValue scan a LEGO minifigure from a photo?",
    answer:
      "Yes. Photograph one minifigure, or a group in the iPhone app, and BrickValue identifies the figure and shows recent sold prices from completed BrickLink sales.",
  },
  {
    question: "How do I check a LEGO set?",
    answer:
      "In the iPhone app, enter the set number. On the web scanner you can also photograph the box so BrickValue can read the number. You then see new and used sold prices, up to 6 months of history, and seller-country filters.",
  },
  {
    question: "Where do the prices come from?",
    answer:
      "Sold prices are averages of completed BrickLink sales. If an item has no recent sales, BrickValue shows the average asking price and labels it as an asking price.",
  },
  {
    question: "Is BrickValue free?",
    answer:
      "BrickValue is free to download on iPhone, with Pro in-app purchases. Scanning and collection features that need Pro are unlocked in the app.",
  },
  {
    question: "Does my collection sync to the cloud?",
    answer:
      "No. Collections are stored on the device. You can export a local copy from the app.",
  },
];

const badges = [
  { name: "TinyLaunch", src: "/home/tinylaunch.svg", width: 440, height: 136, size: "h-9 min-[821px]:h-[46px]" },
  { name: "Uneed", src: "/home/uneed.svg", width: 800, height: 220, size: "h-[29px] min-[821px]:h-[38px]" },
  { name: "Brickset", src: "/home/brickset.png", width: 320, height: 72, size: "h-7 min-[821px]:h-9" },
];

// The strip slides by one copy and starts over, so the rest must fill the widest screen.
// Keep in step with the home-logos keyframes in globals.css.
const LOGO_COPIES = 8;

export default function HomePage() {
  return (
    <main id="top" className={`${figtree.variable} home min-h-dvh overflow-x-clip bg-white font-display font-medium text-ink`}>
      <JsonLd
        data={jsonLdGraph([
          softwareApplicationJsonLd(HOME_DESCRIPTION),
          organizationJsonLd(),
          faqJsonLd(faqs),
        ])}
      />

      <header className="mx-auto flex max-w-[1240px] items-center justify-between gap-6 px-7 py-5">
        <BrandMark iconClassName="h-10 w-10" textClassName="text-xl" />
        <nav aria-label="Page sections" className="hidden gap-[34px] font-semibold min-[821px]:flex">
          <a href="#video">See it work</a>
          <a href="#sets">Sets</a>
          <a href="#sold">Sold prices</a>
          <Link href="/scan">Scanner</Link>
        </nav>
        <a href={appStoreUrl("home-header")} className="home-press rounded-full bg-ink px-[22px] py-[13px] leading-tight font-bold whitespace-nowrap text-white">Get the app</a>
      </header>

      <section className="mx-auto grid max-w-[1240px] gap-y-[18px] px-7 pt-[clamp(8px,5vw,72px)] pb-10 min-[821px]:grid-cols-2 min-[821px]:gap-x-[clamp(36px,6vw,88px)] min-[821px]:gap-y-7">
        <div className="flex flex-col gap-[clamp(12px,1.8vw,26px)] self-end">
          <h1 className="text-[clamp(36px,6.1vw,84px)] leading-[0.98] font-black tracking-[-0.045em] text-balance">Scan your LEGO and find out what it&apos;s worth</h1>
          <p className="max-w-[26em] text-[clamp(18px,1.5vw,21px)] leading-[1.45] text-[#55555d]">Guess what these six sell for. Then watch BrickValue price each one.</p>
          <AppStoreBadge campaign="home-hero" />
        </div>
        <LotGuess />
      </section>

      <section aria-label="Launched on TinyLaunch and Uneed. Retail prices from Brickset." className="home-logos overflow-hidden mask-x-from-82% mask-x-to-100% pt-9 pb-[84px]">
        <ul className="home-logo-track flex w-max items-center motion-reduce:w-full motion-reduce:flex-wrap motion-reduce:justify-center motion-reduce:gap-y-7">
          {Array.from({ length: LOGO_COPIES }, (_, copy) => badges.map(badge => (
            <li key={`${copy}-${badge.name}`} aria-hidden={copy > 0} className={`shrink-0 px-[clamp(20px,3.4vw,52px)] ${copy > 0 ? "motion-reduce:hidden" : ""}`}>
              <Image src={badge.src} alt={copy > 0 ? "" : badge.name} width={badge.width} height={badge.height} unoptimized className={`w-auto ${badge.size}`} />
            </li>
          )))}
        </ul>
      </section>

      <section id="video" className="mx-auto max-w-[1384px] px-5">
        <DemoVideo />
      </section>

      <section id="sets" className="mx-auto grid max-w-[1240px] items-center gap-[clamp(36px,6vw,88px)] px-7 pt-[clamp(72px,9vw,132px)] pb-[clamp(56px,7vw,100px)] lg:grid-cols-2">
        <div className="flex flex-col gap-[22px] lg:order-2">
          <h2 className="home-heading">Got the box? Use the number.</h2>
          <p className="max-w-[23em] text-xl leading-normal text-[#55555d]">See what your set sells for, new or used. Then look back up to 6 months, or pick a country.</p>
        </div>
        <SetHistory />
      </section>

      <section id="sold" className="mx-auto max-w-[1240px] px-7 pb-[clamp(72px,10vw,140px)]">
        <div className="grid items-center gap-[clamp(36px,6vw,88px)] border-t border-line pt-[clamp(56px,7vw,100px)] lg:grid-cols-2">
          <div className="flex flex-col gap-[22px]">
            <h2 className="home-heading">See what buyers really paid.</h2>
            <p className="max-w-[24em] text-xl leading-normal text-[#55555d]">
              <strong className="font-bold text-ink">Our sold prices come from completed BrickLink sales.</strong> BrickValue finds them and works out the average for you.
            </p>
            <p className="max-w-[28em] text-[17px] leading-normal text-[#55555d]">No sales yet? We show the average asking price instead, and label it.</p>
          </div>
          <LatestSales />
        </div>
        {/* Wording required by the BrickLink API terms. Do not edit. */}
        <p className="mt-[clamp(40px,5vw,64px)] max-w-[62em] text-[15px] leading-normal text-quiet">
          The term &apos;BrickLink&apos; is a trademark of the LEGO Group BrickLink. This application uses the BrickLink API but is not endorsed or certified by LEGO BrickLink, Inc.
        </p>
      </section>

      <section className="mx-auto max-w-[1240px] px-7 pb-[clamp(56px,8vw,100px)]">
        <div className="grid gap-10 lg:grid-cols-2">
          <div className="flex flex-col gap-5">
            <h2 className="home-heading">A LEGO scanner for minifigures and sets</h2>
            <p className="text-xl leading-normal text-[#55555d]">
              BrickValue is a LEGO scanner app for iPhone. Point the camera at a minifigure and the app identifies it, then shows what similar figures have actually sold for. For a set, type the number from the box or the instructions. The web scanner can also read a set number from a photo of the box.
            </p>
            <p className="text-[17px] leading-normal text-[#55555d]">
              Collectors use it when they open a blind bag, sort a mixed lot, or check a figure before buying or selling. The useful number is the average of completed sales, not a guess from a single listing.
            </p>
          </div>
          <div className="flex flex-col gap-5">
            <h2 className="home-heading">Sold prices, history, and a collection on your phone</h2>
            <p className="text-xl leading-normal text-[#55555d]">
              After a match, BrickValue shows new and used prices, recent completed sales, and up to 6 months of history. You can filter by seller country when you want a closer read on your market. Market data stays in USD.
            </p>
            <p className="text-[17px] leading-normal text-[#55555d]">
              Save sets and minifigures to a collection on the device and see the total estimated value. Collections stay on the phone. They do not sync to the cloud.
            </p>
            <p className="text-[17px] leading-normal text-[#55555d]">
              Try the <Link href="/scan" className="underline underline-offset-2">web scanner</Link>, read how the <Link href="/lego-minifigure-scanner" className="underline underline-offset-2">LEGO minifigure scanner</Link> works, or see the <Link href="/lego-collection-tracker" className="underline underline-offset-2">collection tracker</Link>.
            </p>
          </div>
        </div>
      </section>

      <FaqList faqs={faqs} />

      <section className="mx-auto max-w-[1384px] px-5 pb-5">
        <div className="flex flex-col items-center gap-[26px] rounded-[clamp(28px,4vw,56px)] bg-ink px-7 py-[clamp(56px,8vw,112px)] text-center text-white">
          <h2 className="text-[clamp(42px,6vw,84px)] leading-[0.98] font-black tracking-[-0.045em] text-balance">Try It Free</h2>
          <AppStoreBadge campaign="home-footer" />
          <p className="text-[15px] text-[#a6a6b0]">Cancel anytime.</p>
        </div>
      </section>

      <footer className="mx-auto flex max-w-[1240px] flex-wrap justify-between gap-x-10 gap-y-5 px-7 pt-10 pb-14 text-[15px] leading-normal text-quiet">
        <p className="max-w-[44em]">LEGO is a trademark of the LEGO Group, which does not sponsor or endorse BrickValue.</p>
        <nav aria-label="Contact and legal" className="flex flex-wrap gap-x-[26px] gap-y-3 text-ink underline underline-offset-2">
          <a href="mailto:HelloBrickval@outlook.com">HelloBrickval@outlook.com</a>
          <Link href="/scan" prefetch={false}>Web scanner</Link>
          <Link href="/lego-minifigure-scanner" prefetch={false}>Minifigure scanner</Link>
          <Link href="/lego-collection-tracker" prefetch={false}>Collection tracker</Link>
          <Link href="/privacy" prefetch={false}>Privacy</Link>
          <Link href="/terms" prefetch={false}>Terms</Link>
        </nav>
      </footer>
    </main>
  );
}
