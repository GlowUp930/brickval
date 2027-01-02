import type { Metadata } from "next";

export const SITE_URL = "https://brickvalue.live";
export const APP_STORE_ID = "6771715475";
export const APP_STORE_URL = `https://apps.apple.com/app/id${APP_STORE_ID}`;

/**
 * App Store Connect provider token (`pt`).
 * TODO: set this to the BrickValue provider token from App Store Connect.
 * Campaign links still include `ct` so each page and placement can be named,
 * but App Analytics attributes installs to a campaign only after `pt` is set.
 */
export const APP_STORE_PROVIDER_TOKEN: string | undefined = undefined;

export function appStoreUrl(campaign: string): string {
  const url = new URL(APP_STORE_URL);
  url.searchParams.set("ct", campaign.slice(0, 40));
  url.searchParams.set("mt", "8");
  if (APP_STORE_PROVIDER_TOKEN) url.searchParams.set("pt", APP_STORE_PROVIDER_TOKEN);
  return url.toString();
}

/**
 * Every page that should appear in search results.
 * Change `updated` only when a page's content changes: Google ignores sitemap dates it can't trust.
 */
export const PUBLIC_PAGES = {
  "/": {
    title: "BrickValue: LEGO Scanner App for Minifigure & Set Values",
    description: "Scan LEGO minifigures with your iPhone, or enter a set number, and see what buyers really paid. Average prices from completed BrickLink sales.",
    updated: "2027-01-02",
  },
  "/scan": {
    title: "LEGO Scanner: Scan Minifigures and Sets | BrickValue",
    description: "Use the BrickValue web scanner to photograph a minifigure or a set box, or type a set number, and check recent sold prices.",
    updated: "2027-01-02",
  },
  "/lego-minifigure-scanner": {
    title: "LEGO Minifigure Scanner & Identifier App | BrickValue",
    description: "Not sure which LEGO minifigure you have? Take a photo with BrickValue to get its name, its catalog number and the average price buyers paid.",
    updated: "2027-01-02",
  },
  "/lego-minifigure-value": {
    title: "LEGO Minifigure Value: What Is Yours Worth? | BrickValue",
    description: "See what LEGO minifigures really sell for, how to check yours in three steps, and why two versions of the same character have different prices.",
    updated: "2027-01-01",
  },
  "/lego-set-value": {
    title: "LEGO Set Value by Number: Check Sold Prices | BrickValue",
    description: "Find out what your LEGO set is worth from the number on the box. See average sold prices, new or used, and up to 6 months of sales.",
    updated: "2027-01-02",
  },
  "/lego-collection-tracker": {
    title: "LEGO Collection Tracker App With Values | BrickValue",
    description: "Keep your LEGO minifigures and sets in one list on your iPhone. See what the whole collection is worth and how its value has changed.",
    updated: "2027-01-02",
  },
  "/lego-value": {
    title: "LEGO Value Checker: What Is Your LEGO Worth?",
    description: "Check the value of LEGO sets and minifigures from completed BrickLink sales, or add up a whole lot.",
    updated: "2027-01-02",
  },
  "/blog": {
    title: "LEGO Guides: Scanning, Value and Selling | BrickValue",
    description: "Practical BrickValue guides for scanning minifigures, checking LEGO value, and pricing a collection before you sell.",
    updated: "2027-01-02",
  },
  "/blog/scan-lego-blind-bags": {
    title: "How to Scan LEGO Blind Bags and Minifigure Boxes",
    description: "What blind-bag and box scanning can and cannot tell you, and how to check a figure's value afterwards.",
    updated: "2027-01-02",
  },
  "/blog/how-to-price-lego-before-selling": {
    title: "How to Price LEGO Before You Sell It | BrickValue",
    description: "A practical way to price a LEGO collection or lot before selling, using completed sales, condition, and a clear asking price.",
    updated: "2027-01-02",
  },
  "/privacy": {
    title: "Privacy Policy | BrickValue",
    description: "Privacy policy for BrickValue, including data collection, camera use, payments, analytics, and account deletion.",
    updated: "2026-12-29",
  },
  "/terms": {
    title: "Terms | BrickValue",
    description: "Read the BrickValue terms for LEGO set identification, USD market value estimates, purchases, subscriptions, account deletion, and LEGO trademark disclaimers.",
    updated: "2026-12-29",
  },
  "/delete-account": {
    title: "Delete Your Account | BrickValue",
    description: "Delete your BrickValue account and understand what account data, scan counters, and subscription status will be removed.",
    updated: "2026-12-29",
  },
};

export type PublicPath = keyof typeof PUBLIC_PAGES;

export const GUIDES: { href: PublicPath; label: string }[] = [
  { href: "/lego-minifigure-scanner", label: "Minifigure scanner" },
  { href: "/lego-minifigure-value", label: "Minifigure values" },
  { href: "/lego-set-value", label: "Set values" },
  { href: "/lego-collection-tracker", label: "Collection tracker" },
  { href: "/lego-value", label: "LEGO value" },
  { href: "/blog", label: "Guides" },
];

export const BLOG_POSTS: { href: PublicPath; label: string; summary: string }[] = [
  {
    href: "/blog/scan-lego-blind-bags",
    label: "Scanning LEGO blind bags and boxes",
    summary: "What a sealed bag can and cannot tell you, and how to check a figure after you open it.",
  },
  {
    href: "/blog/how-to-price-lego-before-selling",
    label: "How to price LEGO before selling",
    summary: "Price a collection or lot from completed sales, condition, and what you are willing to accept.",
  },
];

const shareImage = {
  url: "/home/share.jpg",
  width: 1200,
  height: 630,
  alt: "Find out what your LEGO is worth, beside a photo of six minifigures",
};

export function pageMetadata(path: PublicPath): Metadata {
  const { title, description } = PUBLIC_PAGES[path];
  return {
    title,
    description,
    alternates: { canonical: path },
    itunes: { appId: APP_STORE_ID },
    openGraph: { type: "website", url: path, siteName: "BrickValue", title, description, images: [shareImage] },
    twitter: { card: "summary_large_image", title, description, images: [shareImage] },
  };
}

export function faqStructuredData(questions: { question: string; answer: string }[]) {
  return {
    "@type": "FAQPage",
    mainEntity: questions.map(({ question, answer }) => ({
      "@type": "Question",
      name: question,
      acceptedAnswer: { "@type": "Answer", text: answer },
    })),
  };
}

export function articleStructuredData(path: PublicPath) {
  const { title, description, updated } = PUBLIC_PAGES[path];
  return {
    "@type": "Article",
    headline: title,
    description,
    dateModified: updated,
    author: { "@type": "Organization", name: "BrickValue", url: `${SITE_URL}/` },
    publisher: { "@id": `${SITE_URL}/#organization` },
    mainEntityOfPage: `${SITE_URL}${path}`,
    image: `${SITE_URL}/home/share.jpg`,
  };
}

/** Tells search engines what the site and the app are called. Google reads the site name from the homepage only. */
export const homeStructuredData = {
  "@context": "https://schema.org",
  "@graph": [
    {
      "@type": "WebSite",
      name: "BrickValue",
      alternateName: ["BrickValue: Minifig Scanner", "brickvalue.live"],
      url: `${SITE_URL}/`,
    },
    {
      "@type": "Organization",
      "@id": `${SITE_URL}/#organization`,
      name: "BrickValue",
      url: `${SITE_URL}/`,
      logo: `${SITE_URL}/icon.png`,
    },
    {
      "@type": "SoftwareApplication",
      name: "BrickValue",
      applicationCategory: "LifestyleApplication",
      operatingSystem: "iOS",
      url: `${SITE_URL}/`,
      installUrl: APP_STORE_URL,
      description: PUBLIC_PAGES["/"].description,
      offers: {
        "@type": "Offer",
        price: "0",
        priceCurrency: "USD",
        description: "Free to download, with BrickValue Pro in-app purchases.",
      },
      image: `${SITE_URL}/icon.png`,
      publisher: { "@id": `${SITE_URL}/#organization` },
    },
    faqStructuredData([
      {
        question: "Can BrickValue scan a LEGO minifigure from a photo?",
        answer: "Yes. On iPhone, photograph a minifigure and BrickValue identifies it, then shows recent sold prices from completed BrickLink sales.",
      },
      {
        question: "How do I check a LEGO set?",
        answer: "In the iPhone app, enter the set number. Sets are looked up by number. Scanning is for minifigures.",
      },
      {
        question: "Where do the prices come from?",
        answer: "Sold prices are averages of completed BrickLink sales. If an item has no recent sales, BrickValue shows the average asking price and labels it.",
      },
    ]),
  ],
};
