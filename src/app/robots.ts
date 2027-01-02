import type { MetadataRoute } from "next";
import { SITE_URL } from "@/lib/site";

export default function robots(): MetadataRoute.Robots {
  return {
    rules: [
      {
        userAgent: "*",
        // Public pages load their prices from this address, so search engines need it to see them.
        allow: ["/", "/scan", "/api/home-prices"],
        disallow: [
          "/account",
          "/api/",
          "/bulk",
          "/onboarding",
          "/upgrade",
        ],
      },
    ],
    sitemap: `${SITE_URL}/sitemap.xml`,
    host: SITE_URL,
  };
}
