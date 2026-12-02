import type { Metadata, Viewport } from "next";
import { Bricolage_Grotesque, Inter } from "next/font/google";
import { BRAND, HOME, TAGLINE } from "@/lib/copy";
import Toaster from "@/components/safety/Toaster";
import LocationSync from "@/components/LocationSync";
import "./globals.css";

// Títulos y números: Bricolage Grotesque 800. Cuerpo: Inter 400–700.
const display = Bricolage_Grotesque({ subsets: ["latin"], axes: ["opsz"], variable: "--font-display", display: "swap" });
const body = Inter({ subsets: ["latin"], variable: "--font-body", display: "swap" });

const SITE_URL = process.env.NEXT_PUBLIC_SITE_URL ?? "https://spotmybrew.com";

export const metadata: Metadata = {
  metadataBase: new URL(SITE_URL),
  title: { default: `${BRAND} · ${TAGLINE}`, template: `%s · ${BRAND}` },
  description: HOME.metaDescription,
  applicationName: BRAND,
  openGraph: {
    type: "website",
    siteName: BRAND,
    locale: "es_MX",
    title: `${BRAND} · ${TAGLINE}`,
    description: HOME.metaDescription,
  },
  // Íconos e imagen para compartir: archivos favicon.ico, icon.png, apple-icon.png y opengraph-image.png en app/.
  twitter: { card: "summary_large_image", title: `${BRAND} · ${TAGLINE}`, description: HOME.metaDescription },
};

export const viewport: Viewport = {
  themeColor: "#120e0b",
  width: "device-width",
  initialScale: 1,
};

// `modal`: slot @modal (calificar en modal encima de la página actual).
export default function RootLayout({ children, modal }: Readonly<{ children: React.ReactNode; modal: React.ReactNode }>) {
  return (
    <html lang="es" className={`${display.variable} ${body.variable}`}>
      <body>
        {children}
        {modal}
        <Toaster />
        <LocationSync />
      </body>
    </html>
  );
}
