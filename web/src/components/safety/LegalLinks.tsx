import Link from "next/link";
import { LEGAL } from "@/lib/copy";
import styles from "./Safety.module.css";

// Privacidad · Términos · Soporte (para hojas y menús).
export default function LegalLinks() {
  return (
    <nav className={styles.links} aria-label={LEGAL.navLabel}>
      <Link href="/privacidad">{LEGAL.privacy}</Link>
      <Link href="/terminos">{LEGAL.terms}</Link>
      <Link href="/soporte">{LEGAL.support}</Link>
    </nav>
  );
}
