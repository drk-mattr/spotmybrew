import type { Metadata, Viewport } from "next";
import { Bricolage_Grotesque, Inter } from "next/font/google";
import { BRAND, TAGLINE } from "@/lib/copy";
import { APP_STORE_ID } from "@/lib/invite";
import Toaster from "@/components/safety/Toaster";
import LocationSync from "@/components/LocationSync";
import { I18nProvider } from "@/i18n/client";
import { localeInfo } from "@/i18n/locales";
import { getMessages } from "@/i18n/messages";
import { getLocale, getT } from "@/i18n/server";
import "./globals.css";

// Títulos y números: Bricolage Grotesque 800. Cuerpo: Inter 400–700.
const display = Bricolage_Grotesque({ subsets: ["latin"], axes: ["opsz"], variable: "--font-display", display: "swap" });
const body = Inter({ subsets: ["latin"], variable: "--font-body", display: "swap" });

const SITE_URL = process.env.NEXT_PUBLIC_SITE_URL ?? "https://spotmybrew.com";

export async function generateMetadata(): Promise<Metadata> {
  const t = await getT();
  const description = t("meta.description");
  return {
    metadataBase: new URL(SITE_URL),
    title: { default: `${BRAND} · ${TAGLINE}`, template: `%s · ${BRAND}` },
    description,
    applicationName: BRAND,
    openGraph: {
      type: "website",
      siteName: BRAND,
      locale: localeInfo(t.locale).og,
      title: `${BRAND} · ${TAGLINE}`,
      description,
    },
    // Íconos e imagen para compartir: archivos favicon.ico, icon.png, apple-icon.png y opengraph-image.png en app/.
    twitter: { card: "summary_large_image", title: `${BRAND} · ${TAGLINE}`, description },
    // Smart App Banner de Safari en iPhone: "Abrir"/"Obtener" SpotMyBrew en el App Store.
    itunes: { appId: APP_STORE_ID },
  };
}

export const viewport: Viewport = {
  themeColor: "#120e0b",
  width: "device-width",
  initialScale: 1,
};

// `modal`: slot @modal (calificar en modal encima de la página actual).
// Idioma: cookie smb_locale → usuario → Accept-Language → es (src/i18n). Los Client Components lo leen con useT().
export default async function RootLayout({ children, modal }: Readonly<{ children: React.ReactNode; modal: React.ReactNode }>) {
  const locale = await getLocale();
  return (
    <html lang={locale} className={`${display.variable} ${body.variable}`}>
      <body>
        <I18nProvider locale={locale} messages={getMessages(locale)}>
          {children}
          {modal}
          <Toaster />
          <LocationSync />
        </I18nProvider>
      </body>
    </html>
  );
}
