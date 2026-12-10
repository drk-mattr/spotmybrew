import Link from "next/link";
import { BRAND, CONTACT_EMAIL } from "@/lib/copy";
import { getT } from "@/i18n/server";
import { getViewer } from "@/lib/viewer";
import AppDownload from "./AppDownload";
import BrandLogo from "./BrandLogo";
import LanguagePicker from "./LanguagePicker";
import styles from "./SiteFooter.module.css";

// Pie del sitio con los links legales y de ayuda, y el selector de idioma (no sale en la portada del mapa a pantalla completa).
export default async function SiteFooter() {
  const [t, viewer] = await Promise.all([getT(), getViewer()]);
  return (
    <footer className={styles.footer}>
      <div className={styles.inner}>
        <span className={styles.brand}>
          <BrandLogo size={28} decorative />
          <span>
            © 2026 {BRAND} · {t("legal.madeIn")}
          </span>
        </span>
        <AppDownload />
        <div className={styles.right}>
          <nav className={styles.nav} aria-label={t("legal.navLabel")}>
            <Link href="/privacidad">{t("legal.privacy")}</Link>
            <Link href="/terminos">{t("legal.terms")}</Link>
            <Link href="/soporte">{t("legal.support")}</Link>
            <a href={`mailto:${CONTACT_EMAIL}`}>{CONTACT_EMAIL}</a>
          </nav>
          <LanguagePicker variant="select" loggedIn={Boolean(viewer)} />
        </div>
      </div>
    </footer>
  );
}
