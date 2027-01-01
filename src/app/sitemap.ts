import type { MetadataRoute } from "next";
import { PUBLIC_PAGES, SITE_URL } from "@/lib/site";

export default function sitemap(): MetadataRoute.Sitemap {
  return Object.entries(PUBLIC_PAGES).map(([path, { updated }]) => ({ url: `${SITE_URL}${path}`, lastModified: updated }));
}
