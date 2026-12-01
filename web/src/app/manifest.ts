import type { MetadataRoute } from "next";

export default function manifest(): MetadataRoute.Manifest {
  return {
    name: "SpotMyBrew",
    short_name: "SpotMyBrew",
    description: "Califica cada café que te tomas.",
    start_url: "/inicio",
    display: "standalone",
    background_color: "#fbf7f2",
    theme_color: "#fbf7f2",
    lang: "es",
    icons: [
      { src: "/icon.svg", sizes: "any", type: "image/svg+xml" },
      { src: "/icon-512.png", sizes: "512x512", type: "image/png" },
      { src: "/apple-icon.png", sizes: "180x180", type: "image/png" },
    ],
  };
}
