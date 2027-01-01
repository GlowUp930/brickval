import { Figtree } from "next/font/google";
import Link from "next/link";
import { BrandMark } from "@/components/BrandMark";
import { AppStoreBadge } from "@/components/home/AppStoreBadge";
import { appStoreUrl } from "@/lib/site";

const figtree = Figtree({
  variable: "--font-display",
  subsets: ["latin"],
  display: "swap",
});

export function MarketingShell({
  children,
  campaignPrefix,
}: {
  children: React.ReactNode;
  campaignPrefix: string;
}) {
  return (
    <main
      className={`${figtree.variable} home min-h-dvh overflow-x-clip bg-white font-display font-medium text-ink`}
    >
      <header className="mx-auto flex max-w-[1240px] items-center justify-between gap-6 px-7 py-5">
        <Link href="/" className="inline-flex items-center">
          <BrandMark iconClassName="h-10 w-10" textClassName="text-xl" />
        </Link>
        <nav
          aria-label="Site"
          className="hidden gap-[28px] font-semibold min-[821px]:flex"
        >
          <Link href="/scan">Web scanner</Link>
          <Link href="/lego-minifigure-scanner">Minifigure scanner</Link>
          <Link href="/lego-collection-tracker">Collection tracker</Link>
        </nav>
        <a
          href={appStoreUrl(`${campaignPrefix}-header`)}
          className="home-press rounded-full bg-ink px-[22px] py-[13px] leading-tight font-bold whitespace-nowrap text-white"
        >
          Get the app
        </a>
      </header>
      {children}
      <footer className="mx-auto flex max-w-[1240px] flex-wrap justify-between gap-x-10 gap-y-5 px-7 pt-10 pb-14 text-[15px] leading-normal text-quiet">
        <p className="max-w-[44em]">
          LEGO is a trademark of the LEGO Group, which does not sponsor or
          endorse BrickValue.
        </p>
        <nav
          aria-label="Contact and legal"
          className="flex flex-wrap gap-x-[26px] gap-y-3 text-ink underline underline-offset-2"
        >
          <a href="mailto:HelloBrickval@outlook.com">HelloBrickval@outlook.com</a>
          <Link href="/scan" prefetch={false}>
            Web scanner
          </Link>
          <Link href="/lego-minifigure-scanner" prefetch={false}>
            Minifigure scanner
          </Link>
          <Link href="/lego-collection-tracker" prefetch={false}>
            Collection tracker
          </Link>
          <Link href="/privacy" prefetch={false}>
            Privacy
          </Link>
          <Link href="/terms" prefetch={false}>
            Terms
          </Link>
        </nav>
      </footer>
    </main>
  );
}

export function MarketingCta({
  heading,
  campaign,
}: {
  heading: string;
  campaign: string;
}) {
  return (
    <section className="mx-auto max-w-[1384px] px-5 pb-5">
      <div className="flex flex-col items-center gap-[26px] rounded-[clamp(28px,4vw,56px)] bg-ink px-7 py-[clamp(56px,8vw,112px)] text-center text-white">
        <h2 className="text-[clamp(36px,6vw,72px)] leading-[0.98] font-black tracking-[-0.045em] text-balance">
          {heading}
        </h2>
        <AppStoreBadge campaign={campaign} />
        <p className="text-[15px] text-[#a6a6b0]">
          Free on iPhone, with Pro in-app purchases. Cancel anytime.
        </p>
      </div>
    </section>
  );
}

export function FaqList({
  faqs,
}: {
  faqs: { question: string; answer: string }[];
}) {
  return (
    <section className="mx-auto max-w-[1240px] px-7 pb-[clamp(56px,8vw,100px)]">
      <h2 className="home-heading mb-8">Questions</h2>
      <div className="grid gap-6 md:grid-cols-2">
        {faqs.map((faq) => (
          <article
            key={faq.question}
            className="rounded-2xl border border-line px-5 py-5"
          >
            <h3 className="text-xl font-black tracking-tight">{faq.question}</h3>
            <p className="mt-3 text-[17px] leading-normal text-[#55555d]">
              {faq.answer}
            </p>
          </article>
        ))}
      </div>
    </section>
  );
}
