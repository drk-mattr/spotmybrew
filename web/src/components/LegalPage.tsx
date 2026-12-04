import { getT } from "@/i18n/server";
import styles from "./LegalPage.module.css";

export { styles as legal };

// Esqueleto de las páginas legales: título, intro, índice lateral en escritorio y secciones.
// `spanishOnly`: el texto solo existe en español (privacidad, términos); en otros idiomas sale un aviso arriba.
export default async function LegalPage({
  eyebrow,
  title,
  lead,
  updated,
  toc,
  spanishOnly = false,
  children,
}: {
  eyebrow: string;
  title: string;
  lead: React.ReactNode;
  updated?: string;
  toc?: { id: string; label: string }[];
  spanishOnly?: boolean;
  children: React.ReactNode;
}) {
  const t = await getT();
  const note = spanishOnly && t.locale !== "es";
  return (
    <main className={styles.page} lang={spanishOnly ? "es" : undefined}>
      {note && (
        <p className={styles.note} lang={t.locale} role="note">
          {t("legal.spanishOnly")}
        </p>
      )}
      <header className={styles.hero}>
        <span className={styles.eyebrow}>{eyebrow}</span>
        <h1 className={styles.title}>{title}</h1>
        <p className={styles.lead}>{lead}</p>
        {updated && <span className={styles.meta}>{t("legalPage.updated", { date: updated })}</span>}
      </header>
      <div className={styles.grid}>
        {toc ? (
          <nav className={styles.toc} aria-label={t("legalPage.onThisPage")}>
            <span>{t("legalPage.onThisPageTitle")}</span>
            {toc.map((item) => (
              <a key={item.id} href={`#${item.id}`}>
                {item.label}
              </a>
            ))}
          </nav>
        ) : (
          <div className={styles.toc} />
        )}
        <div className={styles.body}>{children}</div>
      </div>
    </main>
  );
}

export function Section({ id, title, children }: { id: string; title: string; children: React.ReactNode }) {
  return (
    <section id={id} aria-labelledby={`${id}-t`}>
      <h2 id={`${id}-t`}>{title}</h2>
      {children}
    </section>
  );
}
