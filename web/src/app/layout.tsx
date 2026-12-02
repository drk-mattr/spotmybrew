import type { Metadata, Viewport } from "next";
import { Bricolage_Grotesque, Inter } from "next/font/google";
import { BRAND, HOME, TAGLINE } from "@/lib/copy";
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
  icons: { icon: "/icon.svg", apple: "/apple-icon.png" },
  openGraph: {
    type: "website",
    siteName: BRAND,
    locale: "es_MX",
    title: `${BRAND} · ${TAGLINE}`,
    description: HOME.metaDescription,
    images: [{ url: "/icon-512.png", width: 512, height: 512, alt: BRAND }],
  },
  twitter: { card: "summary", title: `${BRAND} · ${TAGLINE}`, description: HOME.metaDescription, images: ["/icon-512.png"] },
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
      </body>
    </html>
  );
}
