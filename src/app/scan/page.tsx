import Link from "next/link";
import { BrandMark } from "@/components/BrandMark";
import { AppStoreBadge } from "@/components/home/AppStoreBadge";
import { ScanClient } from "@/components/scan/ScanClient";
import { GUIDES, appStoreUrl, faqStructuredData, pageMetadata } from "@/lib/site";

export const metadata = pageMetadata("/scan");

const faqs = [
  {
    question: "What can the web scanner identify?",
    answer: "Photograph a minifigure, photograph a set box so the set number can be read, or type the set number.",
  },
  {
    question: "Does the iPhone app scan set boxes?",
    answer: "No. In the iPhone app, sets are looked up by number. Scanning is for minifigures.",
  },
  {
    question: "Are the prices sold prices or asking prices?",
    answer: "BrickValue prefers completed BrickLink sales. If there are no sales yet, it shows the average asking price and labels it.",
  },
];

export default function ScanPage() {
  return (
    <div className="guide min-h-dvh overflow-x-clip bg-[var(--background)] text-[var(--foreground)]">
      <script
        type="application/ld+json"
        dangerouslySetInnerHTML={{
          __html: JSON.stringify({ "@context": "https://schema.org", "@graph": [faqStructuredData(faqs)] }),
        }}
      />
      <header className="mx-auto flex max-w-6xl items-center justify-between gap-6 px-5 py-4 sm:px-8">
        <Link href="/" className="rounded-xl"><BrandMark iconClassName="h-10 w-10" textClassName="text-xl" /></Link>
        <a href={appStoreUrl("scanner-header")} className="inline-flex min-h-11 items-center rounded-xl bg-[var(--accent)] px-5 font-bold text-[var(--accent-fg)]">Get the app</a>
      </header>
      <main className="mx-auto flex max-w-6xl flex-col gap-12 px-5 pt-8 pb-16 sm:px-8">
        <div className="grid items-start gap-10 lg:grid-cols-2">
          <div className="flex flex-col items-start gap-6">
            <h1 className="font-display text-[2.4rem] font-extrabold leading-[1.05] tracking-tight text-balance sm:text-5xl">LEGO scanner for minifigures and sets</h1>
            <p className="max-w-md text-lg leading-8 text-[var(--muted-strong)]">
              Photograph a minifigure or a set box, or type a set number. Then check recent sold prices.
            </p>
            <AppStoreBadge campaign="scanner-hero" />
          </div>
          <div className="rounded-3xl border border-[var(--border)] bg-[var(--surface-2)]">
            <ScanClient />
          </div>
        </div>
        <section>
          <h2 className="font-display text-3xl font-extrabold tracking-tight">How the web scanner works</h2>
          <p className="mt-4 max-w-prose text-lg leading-8 text-[var(--muted-strong)]">
            Photograph one minifigure, or photograph a set box so the set number can be read. You can also type the set number. BrickValue then looks up recent prices. Sold prices come from completed BrickLink sales. If there are no sales yet, the page shows an asking price and labels it.
          </p>
          <p className="mt-4 max-w-prose text-lg leading-8 text-[var(--muted-strong)]">
            The iPhone app scans minifigures with the camera. Sets in the app are looked up by number. For a longer guide, see the{" "}
            <Link href="/lego-minifigure-scanner" className="underline underline-offset-4">LEGO minifigure scanner</Link>
            {" "}page, or check{" "}
            <Link href="/lego-value" className="underline underline-offset-4">what your LEGO is worth</Link>.
          </p>
        </section>
        <section className="grid gap-6 sm:grid-cols-3">
          {faqs.map(faq => (
            <article key={faq.question}>
              <h3 className="text-lg font-extrabold">{faq.question}</h3>
              <p className="mt-2 leading-7 text-[var(--muted-strong)]">{faq.answer}</p>
            </article>
          ))}
        </section>
        <AppStoreBadge campaign="scanner-footer" />
        <p className="text-sm leading-6 text-[var(--muted-strong)]">
          The term &apos;BrickLink&apos; is a trademark of the LEGO Group BrickLink. This application uses the BrickLink API but is not endorsed or certified by LEGO BrickLink, Inc.
        </p>
      </main>
      <footer className="mx-auto max-w-6xl px-5 pb-14 text-[15px] leading-6 sm:px-8">
        <nav aria-label="Guides" className="flex flex-wrap gap-x-6 gap-y-3 border-t border-[var(--border)] pt-8 font-bold underline underline-offset-4">
          {GUIDES.map(({ href, label }) => <Link key={href} href={href} prefetch={false}>{label}</Link>)}
        </nav>
      </footer>
    </div>
  );
}
