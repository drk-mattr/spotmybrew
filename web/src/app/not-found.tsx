import Link from "next/link";
import { getT } from "@/i18n/server";
import BrandLogo from "@/components/BrandLogo";
import SiteFooter from "@/components/SiteFooter";
import SiteHeader from "@/components/SiteHeader";

// 404 de todo el sitio (rutas que no existen y notFound()): con la marca en vez de la página genérica de Next.
export default async function NotFound() {
  const t = await getT();
  return (
    <>
      <SiteHeader />
      <main className="wrap" style={{ minHeight: "60dvh", display: "flex", flexDirection: "column", alignItems: "center", justifyContent: "center", gap: 18, padding: "56px 24px", textAlign: "center" }}>
        <BrandLogo size={112} />
        <h1 className="h1" style={{ fontSize: 40 }}>
          {t("notFound.title")}
        </h1>
        <p style={{ margin: 0, fontSize: 16, lineHeight: 1.5, color: "var(--muted)", maxWidth: 360 }}>{t("notFound.lead")}</p>
        <Link href="/" className="btn" style={{ width: "auto", height: 52, padding: "0 28px", fontSize: 16 }}>
          {t("notFound.cta")}
        </Link>
      </main>
      <SiteFooter />
    </>
  );
}
