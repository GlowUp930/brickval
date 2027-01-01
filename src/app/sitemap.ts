import type { MetadataRoute } from "next";
import { SITE_URL } from "@/lib/site";

const publicRoutes = [
  { path: "/", priority: 1 },
  { path: "/scan", priority: 0.9 },
  { path: "/lego-minifigure-scanner", priority: 0.9 },
  { path: "/lego-collection-tracker", priority: 0.8 },
  { path: "/privacy", priority: 0.4 },
  { path: "/terms", priority: 0.4 },
  { path: "/delete-account", priority: 0.3 },
];

export default function sitemap(): MetadataRoute.Sitemap {
  const lastModified = new Date();

  return publicRoutes.map(({ path, priority }) => ({
    url: path === "/" ? `${SITE_URL}/` : `${SITE_URL}${path}`,
    lastModified,
    changeFrequency: path === "/" || path === "/scan" ? "weekly" : "monthly",
    priority,
  }));
}
