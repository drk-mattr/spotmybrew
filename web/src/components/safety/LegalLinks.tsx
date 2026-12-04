"use client";

import Link from "next/link";
import { useT } from "@/i18n/client";
import styles from "./Safety.module.css";

// Privacidad · Términos · Soporte (para hojas y menús).
export default function LegalLinks() {
  const t = useT();
  return (
    <nav className={styles.links} aria-label={t("legal.navLabel")}>
      <Link href="/privacidad">{t("legal.privacy")}</Link>
      <Link href="/terminos">{t("legal.terms")}</Link>
      <Link href="/soporte">{t("legal.support")}</Link>
    </nav>
  );
}
