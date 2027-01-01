import type { MetadataRoute } from "next";
import { SITE_URL } from "@/lib/site";

export default function robots(): MetadataRoute.Robots {
  return {
    rules: [
      {
        userAgent: "*",
        allow: [
          "/",
          "/scan",
          "/lego-minifigure-scanner",
          "/lego-collection-tracker",
          "/privacy",
          "/terms",
          "/delete-account",
        ],
        disallow: [
          "/account",
          "/api/",
          "/bulk",
          "/onboarding",
          "/result",
          "/upgrade",
        ],
      },
    ],
    sitemap: `${SITE_URL}/sitemap.xml`,
    host: SITE_URL,
  };
}
