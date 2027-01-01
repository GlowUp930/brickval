import type { MetadataRoute } from "next";

export default function manifest(): MetadataRoute.Manifest {
  return {
    name: "BrickValue - LEGO Set Value Scanner",
    short_name: "BrickValue",
    description:
      "Scan LEGO minifigures and sets to see what they sell for, based on completed BrickLink sales.",
    start_url: "/",
    scope: "/",
    display: "standalone",
    background_color: "#15111b",
    theme_color: "#f5c835",
    icons: [
      {
        src: "/icon.png",
        sizes: "512x512",
        type: "image/png",
        purpose: "any",
      },
      {
        src: "/icon.png",
        sizes: "512x512",
        type: "image/png",
        purpose: "maskable",
      },
    ],
  };
}
