import type { Metadata } from "next";

export const SITE_URL = "https://brickvalue.live";
export const SITE_NAME = "BrickValue";
export const APP_STORE_ID = "6771715475";
export const APP_STORE_BASE_URL = `https://apps.apple.com/app/id${APP_STORE_ID}`;

/**
 * App Store Connect provider token (`pt`).
 * TODO: set this to the BrickValue provider token from App Store Connect.
 * Campaign links still include `ct` so each page and placement can be named,
 * but App Analytics attributes installs to a campaign only after `pt` is set.
 */
export const APP_STORE_PROVIDER_TOKEN: string | undefined = undefined;

export const HOME_TITLE =
  "LEGO Scanner App: Scan Sets & Minifigures, See Their Value | BrickValue";
export const HOME_DESCRIPTION =
  "Scan LEGO minifigures and sets with your iPhone and see what they sell for, based on completed BrickLink sales. Try BrickValue free.";

const DEFAULT_OG_IMAGE = {
  url: "/icon.png",
  width: 512,
  height: 512,
  alt: "BrickValue app icon",
};

export function appStoreUrl(campaign: string): string {
  const url = new URL(APP_STORE_BASE_URL);
  url.searchParams.set("ct", campaign.slice(0, 40));
  url.searchParams.set("mt", "8");
  if (APP_STORE_PROVIDER_TOKEN) {
    url.searchParams.set("pt", APP_STORE_PROVIDER_TOKEN);
  }
  return url.toString();
}

export function pageMetadata({
  title,
  description,
  path,
}: {
  title: string;
  description: string;
  path: string;
}): Metadata {
  const url = path === "/" ? SITE_URL : `${SITE_URL}${path}`;
  return {
    title,
    description,
    alternates: { canonical: path },
    openGraph: {
      type: "website",
      url,
      siteName: SITE_NAME,
      title,
      description,
      images: [DEFAULT_OG_IMAGE],
    },
    twitter: {
      card: "summary",
      title,
      description,
      images: ["/icon.png"],
    },
  };
}

export function organizationJsonLd() {
  return {
    "@type": "Organization",
    name: SITE_NAME,
    url: SITE_URL,
    logo: `${SITE_URL}/icon.png`,
    email: "HelloBrickval@outlook.com",
  };
}

export function softwareApplicationJsonLd(description: string) {
  return {
    "@type": "SoftwareApplication",
    name: SITE_NAME,
    applicationCategory: "LifestyleApplication",
    operatingSystem: "iOS",
    url: SITE_URL,
    downloadUrl: APP_STORE_BASE_URL,
    installUrl: APP_STORE_BASE_URL,
    description,
    image: `${SITE_URL}/icon.png`,
    offers: {
      "@type": "Offer",
      price: "0",
      priceCurrency: "USD",
      availability: "https://schema.org/InStock",
      description: "Free to download, with BrickValue Pro in-app purchases.",
    },
    publisher: organizationJsonLd(),
  };
}

export function faqJsonLd(faqs: { question: string; answer: string }[]) {
  return {
    "@type": "FAQPage",
    mainEntity: faqs.map((faq) => ({
      "@type": "Question",
      name: faq.question,
      acceptedAnswer: {
        "@type": "Answer",
        text: faq.answer,
      },
    })),
  };
}

export function jsonLdGraph(nodes: Record<string, unknown>[]) {
  return {
    "@context": "https://schema.org",
    "@graph": nodes,
  };
}
