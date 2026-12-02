import styles from "./LegalPage.module.css";

export { styles as legal };

// Esqueleto de las páginas legales: título, intro, índice lateral en escritorio y secciones.
export default function LegalPage({
  eyebrow,
  title,
  lead,
  updated,
  toc,
  children,
}: {
  eyebrow: string;
  title: string;
  lead: React.ReactNode;
  updated?: string;
  toc?: { id: string; label: string }[];
  children: React.ReactNode;
}) {
  return (
    <main className={styles.page}>
      <header className={styles.hero}>
        <span className={styles.eyebrow}>{eyebrow}</span>
        <h1 className={styles.title}>{title}</h1>
        <p className={styles.lead}>{lead}</p>
        {updated && <span className={styles.meta}>Última actualización: {updated}</span>}
      </header>
      <div className={styles.grid}>
        {toc ? (
          <nav className={styles.toc} aria-label="En esta página">
            <span>EN ESTA PÁGINA</span>
            {toc.map((t) => (
              <a key={t.id} href={`#${t.id}`}>
                {t.label}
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
