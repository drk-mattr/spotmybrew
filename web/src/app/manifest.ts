import type { MetadataRoute } from "next";
import { BRAND, TAGLINE } from "@/lib/copy";

// Manifest para "Agregar a pantalla de inicio": nombre y logo oficial (public/brand), colores Night Roast.
export default function manifest(): MetadataRoute.Manifest {
  return {
    name: `${BRAND} · ${TAGLINE}`,
    short_name: BRAND,
    start_url: "/",
    display: "standalone",
    background_color: "#120e0b",
    theme_color: "#120e0b",
    icons: [
      { src: "/brand/icon-192.png", sizes: "192x192", type: "image/png", purpose: "any" },
      { src: "/brand/icon-512.png", sizes: "512x512", type: "image/png", purpose: "any" },
      { src: "/brand/icon-512.png", sizes: "512x512", type: "image/png", purpose: "maskable" },
    ],
  };
}
