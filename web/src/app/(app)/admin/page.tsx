import Link from "next/link";
import { notFound } from "next/navigation";
import { publicApi } from "@/lib/api";
import { getT } from "@/i18n/server";
import type { AdminSummary } from "@/lib/types";
import { getViewer } from "@/lib/viewer";
import styles from "@/components/admin/Admin.module.css";

const LINKS: Partial<Record<keyof AdminSummary, string>> = {
  open_reports: "/admin/reportes",
  pending_claims: "/admin/reclamos",
  users: "/admin/usuarios",
  cafes: "/admin/lugares",
};
const ORDER: (keyof AdminSummary)[] = ["open_reports", "pending_claims", "users", "cafes", "checkins", "checkins_today"];

// Resumen: los números de GET /v1/admin/summary. Reportes y reclamos pendientes resaltan si hay.
export default async function AdminSummaryPage() {
  if (!(await getViewer())?.admin) notFound();
  const [summary, t] = await Promise.all([publicApi<AdminSummary>("/v1/admin/summary"), getT()]);
  if (!summary) return <p className={styles.empty}>{t("common.failed")}</p>;

  return (
    <section className={styles.stats} aria-label={t("admin.tabs.resumen")}>
      {ORDER.map((key) => {
        const value = summary[key] ?? 0;
        const hot = (key === "open_reports" || key === "pending_claims") && value > 0;
        const body = (
          <>
            <b>{t.n(value)}</b>
            <span>{t(`admin.summary.${key}`)}</span>
          </>
        );
        const href = LINKS[key];
        return href ? (
          <Link key={key} href={href} className={`${styles.stat} ${hot ? styles.hot : ""}`}>
            {body}
          </Link>
        ) : (
          <div key={key} className={styles.stat}>
            {body}
          </div>
        );
      })}
    </section>
  );
}
