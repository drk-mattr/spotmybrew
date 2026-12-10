import Link from "next/link";
import { getT } from "@/i18n/server";
import type { MessageKey } from "@/i18n/translate";
import BarChart from "./BarChart";
import { DAYS } from "./Overview";
import styles from "./Super.module.css";
import admin from "../admin/Admin.module.css";

type Counts = { clicks: number; uniques: number; app_opens: number; previews: number };
type Row = { value: string; clicks: number };
type LinkRow = Counts & {
  code: string;
  url: string;
  path: string;
  kind: string | null;
  channel: string | null;
  user: { username: string | null } | null;
  clicks_total: number;
};
export type SuperLinks = {
  totals: Counts & { links: number; links_created: number };
  series: (Counts & { date: string })[];
  breakdown: Record<string, Row[]>;
  links: LinkRow[];
};

const TOTALS = ["clicks", "uniques", "app_opens", "previews", "links_created", "links"] as const;
const SERIES = ["clicks", "uniques", "app_opens", "previews"] as const;
const BREAKDOWN = ["via", "platform", "country", "referrer", "channel", "kind"] as const;

// Links cortos (/s/<code>): clics por día y de dónde vienen (GET /v1/superadmin/links?days=). Solo totales.
export default async function Links({ data, days }: { data: SuperLinks | null; days: number }) {
  const t = await getT();
  const l = (key: string) => t(`superadmin.linkStats.${key}` as MessageKey);
  const value = (dimension: string, v: string) => {
    const known = t.raw<Record<string, string> | undefined>(`superadmin.linkStats.values` as MessageKey)?.[v];
    if (known) return known;
    if (dimension === "country") {
      try {
        return new Intl.DisplayNames([t.intl], { type: "region" }).of(v) ?? v;
      } catch {
        return v;
      }
    }
    return v;
  };
  const fmt = (d: string) => new Date(`${d}T00:00:00Z`).toLocaleDateString(t.intl, { day: "numeric", month: "short", timeZone: "UTC" });

  return (
    <>
      <div className={admin.bar}>
        <div className={`${admin.seg} ${styles.days}`} role="group" aria-label={t("superadmin.range")}>
          {DAYS.map((d) => (
            <Link key={d} href={`/superadmin?tab=links&days=${d}`} aria-current={d === days ? "page" : undefined} style={{ display: "inline-flex", alignItems: "center", height: 34, padding: "0 14px", borderRadius: 17, textDecoration: "none", fontSize: 14, fontWeight: 600, background: d === days ? "var(--accent)" : "none", color: d === days ? "var(--on-accent)" : "var(--muted)" }}>
              {t("superadmin.days", { count: d })}
            </Link>
          ))}
        </div>
      </div>

      {!data ? (
        <p className={styles.empty} role="alert">{t("superadmin.unavailable")}</p>
      ) : (
        <>
          <p className={styles.muted} style={{ margin: 0, fontSize: 13.5 }}>{l("privacy")}</p>
          <section className={styles.section}>
            <h2>{t("superadmin.totalsTitle")}</h2>
            <div className={styles.totals}>
              {TOTALS.map((k) => (
                <div key={k} className={styles.total}>
                  <b>{t.n(data.totals[k] ?? 0)}</b>
                  <span>{l(k)}</span>
                </div>
              ))}
            </div>
          </section>

          <section className={styles.section}>
            <h2>{t("superadmin.seriesTitle", { count: days })}</h2>
            <div className={styles.charts}>
              {SERIES.map((k) => (
                <BarChart key={k} title={l(k)} points={data.series.map((p) => ({ date: p.date, value: p[k] }))} fmt={fmt} num={(n) => t.n(n)} totalLabel={t("superadmin.total")} />
              ))}
            </div>
          </section>

          <section className={styles.section}>
            <h2>{l("breakdownTitle")}</h2>
            <div className={styles.tops}>
              {BREAKDOWN.map((dimension) => (
                <div key={dimension} className={styles.top}>
                  <h3>{l(dimension)}</h3>
                  {data.breakdown[dimension]?.length ? (
                    <ol>
                      {data.breakdown[dimension].map((row, i) => (
                        <li key={row.value}>
                          <span className={styles.rank}>{i + 1}</span>
                          <span className={styles.name} title={row.value}>{value(dimension, row.value)}</span>
                          <span className={styles.val}>{t.n(row.clicks)}</span>
                        </li>
                      ))}
                    </ol>
                  ) : (
                    <p className={styles.muted} style={{ margin: 0, fontSize: 14 }}>{t("superadmin.noData")}</p>
                  )}
                </div>
              ))}
            </div>
          </section>

          <section className={styles.section}>
            <h2>{l("topTitle")}</h2>
            {data.links.length ? (
              <div className={styles.scroll}>
                <table className={styles.table}>
                  <thead>
                    <tr>
                      <th>{l("link")}</th>
                      <th>{l("target")}</th>
                      <th>{l("channel")}</th>
                      <th>{l("by")}</th>
                      {SERIES.map((k) => (
                        <th key={k}>{l(k)}</th>
                      ))}
                      <th>{l("allTime")}</th>
                    </tr>
                  </thead>
                  <tbody>
                    {data.links.map((row) => (
                      <tr key={row.code}>
                        <td>
                          <a href={row.url} target="_blank" rel="noreferrer">/s/{row.code}</a>
                        </td>
                        <td>
                          <Link href={row.path} className={styles.cellText}>{row.path}</Link>
                        </td>
                        <td>{row.channel ?? "—"}</td>
                        <td>{row.user?.username ? <Link href={`/u/${row.user.username}`}>@{row.user.username}</Link> : <span className={styles.muted}>{l("anonymous")}</span>}</td>
                        {SERIES.map((k) => (
                          <td key={k}>{t.n(row[k])}</td>
                        ))}
                        <td>{t.n(row.clicks_total)}</td>
                      </tr>
                    ))}
                  </tbody>
                </table>
              </div>
            ) : (
              <p className={styles.empty}>{t("superadmin.noData")}</p>
            )}
          </section>
        </>
      )}
    </>
  );
}
