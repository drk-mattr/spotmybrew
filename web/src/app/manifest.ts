import type { MetadataRoute } from "next";

export default function manifest(): MetadataRoute.Manifest {
  return {
    name: "SpotMyBrew",
    short_name: "SpotMyBrew",
    description: "Califica cada café y cada cerveza que te tomas.",
    start_url: "/inicio",
    display: "standalone",
    background_color: "#120e0b",
    theme_color: "#120e0b",
    lang: "es",
    icons: [
      { src: "/icon.svg", sizes: "any", type: "image/svg+xml" },
      { src: "/icon-512.png", sizes: "512x512", type: "image/png" },
      { src: "/apple-icon.png", sizes: "180x180", type: "image/png" },
    ],
  };
}
