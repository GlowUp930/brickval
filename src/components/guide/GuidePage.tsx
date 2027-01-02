import Link from "next/link";
import type { ReactNode } from "react";
import { BrandMark } from "@/components/BrandMark";
import { AppStoreBadge } from "@/components/home/AppStoreBadge";
import { GUIDES, appStoreUrl, faqStructuredData } from "@/lib/site";

type Question = { question: string; answer: ReactNode; answerText?: string };

const headingStyle = "font-display text-3xl font-extrabold leading-tight tracking-tight text-balance sm:text-4xl";

const isItFree: Question = {
  question: "Is BrickValue free?",
  answer: "The app is free to download. Using it needs BrickValue Pro, a subscription you can cancel anytime. The yearly plan starts with a free trial.",
};

function plainAnswer(question: Question): string | null {
  if (question.answerText) return question.answerText;
  return typeof question.answer === "string" ? question.answer : null;
}

/** The pages people reach from search. On wide screens the example sits beside the intro and the first section. */
export function GuidePage({ heading, intro, example, firstSection, questions, campaign, extraJsonLd, children }: {
  heading: string;
  intro: string;
  example: ReactNode;
  firstSection: ReactNode;
  questions: Question[];
  campaign: string;
  extraJsonLd?: Record<string, unknown>[];
  children: ReactNode;
}) {
  const faqs = [...questions, isItFree]
    .map(question => {
      const answer = plainAnswer(question);
      return answer ? { question: question.question, answer } : null;
    })
    .filter((item): item is { question: string; answer: string } => item !== null);

  return (
    <div className="guide min-h-dvh overflow-x-clip bg-[var(--background)] text-pretty text-[var(--foreground)]">
      <script
        type="application/ld+json"
        dangerouslySetInnerHTML={{
          __html: JSON.stringify({
            "@context": "https://schema.org",
            "@graph": [faqStructuredData(faqs), ...(extraJsonLd ?? [])],
          }),
        }}
      />
      <header className="mx-auto flex max-w-6xl items-center justify-between gap-6 px-5 py-4 sm:px-8">
        <Link href="/" className="rounded-xl"><BrandMark iconClassName="h-10 w-10" textClassName="text-xl" /></Link>
        <a href={appStoreUrl(`${campaign}-header`)} className="inline-flex min-h-11 items-center rounded-xl bg-[var(--accent)] px-5 font-bold text-[var(--accent-fg)] transition-transform active:scale-[0.98]">Get the app</a>
      </header>

      <main className="mx-auto flex max-w-6xl flex-col gap-24 px-5 pt-8 pb-24 sm:px-8 md:gap-32 md:pt-14 md:pb-32">
        <div className="grid items-start gap-x-16 gap-y-9 md:gap-y-14 lg:grid-cols-2 lg:grid-rows-[auto_auto_1fr]">
          <h1 className="font-display text-[2.4rem] font-extrabold leading-[1.05] tracking-tight text-balance sm:text-5xl md:text-6xl lg:col-span-2 lg:text-7xl">{heading}</h1>
          <div className="flex flex-col items-start gap-7">
            <p className="max-w-md text-lg leading-8 text-[var(--muted-strong)] md:text-xl md:leading-9">{intro}</p>
            <AppStoreBadge campaign={`${campaign}-hero`} />
          </div>
          <div className="lg:row-span-2">{example}</div>
          <div className="mt-15 md:mt-18 lg:mt-4">{firstSection}</div>
        </div>

        {children}

        <section className="flex flex-col gap-10">
          <h2 className={headingStyle}>Common questions</h2>
          <div className="grid gap-x-16 gap-y-10 sm:grid-cols-2">
            {[...questions, isItFree].map(({ question, answer }) => (
              <div key={question}>
                <h3 className="text-xl font-extrabold text-balance">{question}</h3>
                <p className="mt-3 max-w-prose leading-7 text-[var(--muted-strong)]">{answer}</p>
              </div>
            ))}
          </div>
        </section>

        <section className="flex flex-col items-center gap-6 rounded-3xl bg-[var(--accent)] px-6 py-16 text-center text-[var(--accent-fg)] md:py-20">
          <h2 className="font-display text-5xl font-extrabold tracking-tight md:text-6xl">Try It Free</h2>
          <AppStoreBadge campaign={`${campaign}-footer`} />
          <p className="font-semibold">Cancel anytime.</p>
        </section>
      </main>

      <footer className="mx-auto max-w-6xl px-5 pb-14 text-[15px] leading-6 sm:px-8">
        <div className="flex flex-col gap-7 border-t border-[var(--border)] pt-8">
          <nav aria-label="Guides" className="flex flex-wrap gap-x-6 gap-y-3 font-bold underline underline-offset-4">
            {GUIDES.map(({ href, label }) => <Link key={href} href={href} prefetch={false}>{label}</Link>)}
          </nav>
          <nav aria-label="Contact and legal" className="flex flex-wrap gap-x-6 gap-y-3 underline underline-offset-4">
            <a href="mailto:HelloBrickval@outlook.com">HelloBrickval@outlook.com</a>
            <Link href="/scan" prefetch={false}>Web scanner</Link>
            <Link href="/privacy" prefetch={false}>Privacy</Link>
            <Link href="/terms" prefetch={false}>Terms</Link>
          </nav>
          <div className="flex max-w-3xl flex-col gap-3 text-[var(--muted-strong)]">
            <p>LEGO is a trademark of the LEGO Group, which does not sponsor or endorse BrickValue.</p>
            {/* Wording required by the BrickLink API terms. Do not edit. */}
            <p>The term &apos;BrickLink&apos; is a trademark of the LEGO Group BrickLink. This application uses the BrickLink API but is not endorsed or certified by LEGO BrickLink, Inc.</p>
          </div>
        </div>
      </footer>
    </div>
  );
}

/** Steps to follow in order. */
export function Steps({ heading, steps }: { heading: string; steps: ReactNode[] }) {
  return (
    <section className="flex flex-col gap-9">
      <h2 className={headingStyle}>{heading}</h2>
      <ol className="flex flex-col gap-8">
        {steps.map((step, index) => (
          <li key={index} className="flex gap-5">
            <span aria-hidden="true" className="grid size-11 shrink-0 place-items-center rounded-full bg-[var(--accent)] font-display text-xl font-extrabold text-[var(--accent-fg)]">{index + 1}</span>
            <p className="max-w-prose pt-1.5 text-lg leading-8">{step}</p>
          </li>
        ))}
      </ol>
    </section>
  );
}

/** Named things to check, in any order. Two columns wherever there is room. */
export function Facts({ heading, intro, facts }: { heading: string; intro: string; facts: { name: string; text: ReactNode }[] }) {
  return (
    <section className="@container flex flex-col gap-10">
      <div className="flex max-w-2xl flex-col gap-4">
        <h2 className={headingStyle}>{heading}</h2>
        <p className="text-lg leading-8 text-[var(--muted-strong)]">{intro}</p>
      </div>
      <dl className="grid gap-x-16 gap-y-8 @xl:grid-cols-2">
        {facts.map(({ name, text }) => (
          <div key={name} className="border-t-2 border-[var(--foreground)] pt-4">
            <dt className="text-xl font-extrabold">{name}</dt>
            <dd className="mt-2 max-w-prose leading-7 text-[var(--muted-strong)]">{text}</dd>
          </div>
        ))}
      </dl>
    </section>
  );
}

/** One thing worth knowing before you start. */
export function Note({ heading, children }: { heading: string; children: ReactNode }) {
  return (
    <section className="grid gap-x-16 gap-y-4 rounded-3xl border border-[var(--border)] bg-[var(--surface)] p-7 md:p-12 lg:grid-cols-[2fr_3fr]">
      <h2 className={headingStyle}>{heading}</h2>
      <p className="max-w-prose text-lg leading-8">{children}</p>
    </section>
  );
}
