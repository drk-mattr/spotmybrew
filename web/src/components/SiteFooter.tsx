import Link from "next/link";
import { BRAND, LEGAL } from "@/lib/copy";
import styles from "./SiteFooter.module.css";

// Pie del sitio con los links legales y de ayuda (no sale en la portada del mapa a pantalla completa).
export default function SiteFooter() {
  return (
    <footer className={styles.footer}>
      <div className={styles.inner}>
        <span className={styles.brand}>
          © 2026 {BRAND} · Hecho en Tijuana
        </span>
        <nav className={styles.nav} aria-label={LEGAL.navLabel}>
          <Link href="/privacidad">{LEGAL.privacy}</Link>
          <Link href="/terminos">{LEGAL.terms}</Link>
          <Link href="/soporte">{LEGAL.support}</Link>
          <a href={`mailto:${LEGAL.email}`}>{LEGAL.email}</a>
        </nav>
      </div>
    </footer>
  );
}
