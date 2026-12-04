import Link from "next/link";
import { getT } from "@/i18n/server";
import type { SuperOverview } from "@/lib/types";
import BarChart from "./BarChart";
import { label, normalizeAllSeries, normalizeTops, normalizeTotals } from "./data";
import styles from "./Super.module.css";
import admin from "../admin/Admin.module.css";

const HOT = new Set(["open_reports", "pending_claims", "push.failed_24h", "push_failed_24h"]);
export const DAYS = [7, 30, 90];

// Resumen: totales, una gráfica por serie diaria y los tops (GET /v1/superadmin/overview?days=).
export default async function Overview({ data, days }: { data: SuperOverview | null; days: number }) {
  const t = await getT();
  const totals = normalizeTotals(data);
  const series = normalizeAllSeries(data);
  const tops = normalizeTops(data);
  const fmt = (d: string) => {
    const date = new Date(d.length === 10 ? `${d}T00:00:00Z` : d);
    return isNaN(date.getTime()) ? d : date.toLocaleDateString(t.intl, { day: "numeric", month: "short", timeZone: d.length === 10 ? "UTC" : undefined });
  };

  return (
    <>
      <div className={admin.bar}>
        <div className={`${admin.seg} ${styles.days}`} role="group" aria-label={t("superadmin.range")}>
          {DAYS.map((d) => (
            <Link key={d} href={`/superadmin?tab=overview&days=${d}`} aria-current={d === days ? "page" : undefined} style={{ display: "inline-flex", alignItems: "center", height: 34, padding: "0 14px", borderRadius: 17, textDecoration: "none", fontSize: 14, fontWeight: 600, background: d === days ? "var(--accent)" : "none", color: d === days ? "var(--on-accent)" : "var(--muted)" }}>
              {t("superadmin.days", { count: d })}
            </Link>
          ))}
        </div>
      </div>

      {!data ? (
        <p className={styles.empty} role="alert">{t("superadmin.unavailable")}</p>
      ) : (
        <>
          <section className={styles.section}>
            <h2>{t("superadmin.totalsTitle")}</h2>
            {totals.length ? (
              <div className={styles.totals}>
                {totals.map(([k, v]) => (
                  <div key={k} className={`${styles.total} ${HOT.has(k) && v > 0 ? styles.hot : ""}`}>
                    <b>{t.n(v)}</b>
                    <span>{label(t, "totals", k)}</span>
                  </div>
                ))}
              </div>
            ) : (
              <p className={styles.empty}>{t("superadmin.noData")}</p>
            )}
          </section>

          <section className={styles.section}>
            <h2>{t("superadmin.seriesTitle", { count: days })}</h2>
            {series.length ? (
              <div className={styles.charts}>
                {series.map(([k, pts]) => (
                  <BarChart key={k} title={label(t, "series", k)} points={pts} fmt={fmt} num={(n) => t.n(n)} totalLabel={t("superadmin.total")} />
                ))}
              </div>
            ) : (
              <p className={styles.empty}>{t("superadmin.noData")}</p>
            )}
          </section>

          {tops.length > 0 && (
            <section className={styles.section}>
              <h2>{t("superadmin.topsTitle")}</h2>
              <div className={styles.tops}>
                {tops.map(([k, items]) => (
                  <div key={k} className={styles.top}>
                    <h3>{label(t, "tops", k)}</h3>
                    <ol>
                      {items.slice(0, 10).map((it, i) => (
                        <li key={`${it.name}-${i}`}>
                          <span className={styles.rank}>{i + 1}</span>
                          <span className={styles.name} title={it.name}>
                            {it.href ? <Link href={it.href}>{it.name}</Link> : it.name}
                          </span>
                          {it.value != null && <span className={styles.val}>{t.n(it.value)}</span>}
                        </li>
                      ))}
                    </ol>
                  </div>
                ))}
              </div>
            </section>
          )}
        </>
      )}
    </>
  );
}
