"use client";

import Link from "next/link";
import { useState } from "react";
import { clientApi } from "@/lib/client";
import { useT } from "@/i18n/client";
import type { T } from "@/i18n/translate";
import { rating } from "@/lib/format";
import type { AdminReport, AdminUser, Checkin } from "@/lib/types";
import Avatar from "../Avatar";
import { toast } from "../safety/Toaster";
import { dateTime, ListState, Seg } from "./Common";
import { useAsk } from "./useAsk";
import { usePaged } from "./usePaged";
import styles from "./Admin.module.css";

type Status = "open" | "reviewed";
const REASONS = ["spam", "ofensivo", "inapropiado", "otro"] as const;
const reasonLabel = (t: T, r: string) => ((REASONS as readonly string[]).includes(r) ? t(`safety.reasons.${r as (typeof REASONS)[number]}.label`) : r);

type CommentTarget = { id: number; body?: string; user?: Checkin["user"] | null; checkin_id?: number; checkin?: { id: number; cafe?: { id: number; name: string } } | null };

function Target({ report }: { report: AdminReport }) {
  const t = useT();
  if (!report.target) return <p className={styles.sub}>{t("admin.gone")}</p>;
  if (report.target_type === "checkin") {
    const c = report.target as Checkin;
    return (
      <div className={styles.target}>
        {c.photo_url && (
          <a href={c.photo_url} target="_blank" rel="noreferrer" className={styles.thumb}>
            {/* eslint-disable-next-line @next/next/no-img-element */}
            <img src={c.photo_url} alt={t("adminUi.checkinPhoto")} />
          </a>
        )}
        <div className={styles.main}>
          <span className={styles.line}>
            {c.user?.username ? <Link href={`/u/${c.user.username}`}>@{c.user.username}</Link> : <b>{t("common.someone")}</b>} · <Link href={`/cafeterias/${c.cafe.id}?checkin=${c.id}`}>{c.cafe.name}</Link>
            <span style={{ color: "var(--star)", fontWeight: 700 }}>★ {rating(c.rating)}</span>
          </span>
          {c.drink && <span className={styles.sub}>{c.drink}</span>}
          {c.note && <p className={styles.quote}>{c.note}</p>}
        </div>
      </div>
    );
  }
  if ((report.target_type as string) === "comment") {
    const c = report.target as CommentTarget;
    const checkinId = c.checkin?.id ?? c.checkin_id;
    const cafe = c.checkin?.cafe;
    return (
      <div className={styles.target}>
        <div className={styles.main}>
          <span className={styles.line}>
            {c.user?.username ? <Link href={`/u/${c.user.username}`}>@{c.user.username}</Link> : <b>{t("common.someone")}</b>}
            {cafe && checkinId != null && (
              <>
                {" · "}
                <Link href={`/cafeterias/${cafe.id}?checkin=${checkinId}`}>{cafe.name}</Link>
              </>
            )}
          </span>
          {c.body && <p className={styles.quote}>{c.body}</p>}
        </div>
      </div>
    );
  }
  const u = report.target as AdminUser;
  return (
    <div className={styles.target}>
      <Avatar user={u} size={44} />
      <div className={styles.main}>
        <span className={styles.line}>
          {u.username ? <Link href={`/u/${u.username}`}>@{u.username}</Link> : <b>{u.display_name}</b>}
          {u.display_name && u.username && <span className="muted">{u.display_name}</span>}
        </span>
        <span className={styles.sub}>
          {u.email && <span>{u.email}</span>}
          <span>{t("adminUi.checkins", { count: u.checkins_count })}</span>
        </span>
      </div>
    </div>
  );
}

// Reportes abiertos / revisados con acciones Descartar · Borrar contenido · Banear.
export default function Reports() {
  const t = useT();
  const [status, setStatus] = useState<Status>("open");
  const list = usePaged<AdminReport>(`/admin/reports?status=${status}`);
  const [ask, dialog] = useAsk();
  const [busy, setBusy] = useState<number | null>(null);

  async function review(r: AdminReport, action: "dismiss" | "remove" | "ban") {
    await clientApi(`/admin/reports/${r.id}/review`, { method: "POST", body: JSON.stringify({ action }) });
    // El API cierra todos los reportes abiertos del mismo target.
    const same = (x: AdminReport) => x.target_type === r.target_type && x.target != null && r.target != null && x.target.id === r.target.id;
    list.items.filter((x) => x.id === r.id || same(x)).forEach((x) => list.remove(x.id));
  }

  async function dismiss(r: AdminReport) {
    setBusy(r.id);
    try {
      await review(r, "dismiss");
      toast(t("admin.dismissed"));
    } catch (e) {
      toast(e instanceof Error ? e.message : t("common.tryAgain"));
    } finally {
      setBusy(null);
    }
  }

  const author = (r: AdminReport) =>
    r.target_type === "user" ? (r.target as AdminUser | null)?.username : (r.target as Checkin | CommentTarget | null)?.user?.username;

  return (
    <>
      <div className={styles.bar}>
        <Seg
          label={t("adminUi.status")}
          value={status}
          onChange={setStatus}
          options={[
            { value: "open", label: t("admin.open") },
            { value: "reviewed", label: t("admin.reviewed") },
          ]}
        />
      </div>
      <div className={styles.list}>
        {list.items.map((r) => {
          const who = author(r);
          return (
            <article key={r.id} className={styles.item}>
              <div className={styles.main}>
                <span className={styles.line}>
                  <span className={`${styles.tag} ${styles.red}`}>{reasonLabel(t, r.reason)}</span>
                  <span className={styles.tag}>{t(r.target_type === "checkin" ? "adminUi.targetCheckin" : (r.target_type as string) === "comment" ? "adminUi.targetComment" : "adminUi.targetUser")}</span>
                  {r.reports_count > 1 && <span className={`${styles.tag} ${styles.amber}`}>{t("admin.reportsCount", { count: r.reports_count })}</span>}
                </span>
                <span className={styles.sub}>
                  <span>
                    {t("admin.reportedBy")}{" "}
                    {r.reporter?.username ? <Link href={`/u/${r.reporter.username}`}>@{r.reporter.username}</Link> : t("common.someone")}
                  </span>
                  <time dateTime={r.created_at}>{dateTime(r.created_at, t)}</time>
                  {r.reviewed_at && <span>{t("adminUi.reviewedAt", { date: dateTime(r.reviewed_at, t) })}</span>}
                </span>
                {r.details && <p className={styles.quote}>“{r.details}”</p>}
                <Target report={r} />
              </div>
              {status === "open" && (
                <div className={styles.actions}>
                  <button type="button" className={styles.btn} disabled={busy === r.id} onClick={() => dismiss(r)}>
                    {t("admin.dismiss")}
                  </button>
                  {(r.target_type === "checkin" || (r.target_type as string) === "comment") && r.target && (
                    <button
                      type="button"
                      className={`${styles.btn} ${styles.danger}`}
                      onClick={() =>
                        ask({
                          title: r.target_type === "checkin" ? t("admin.removeTitle") : t("admin.removeCommentTitle"),
                          lead: r.target_type === "checkin" ? t("admin.removeLead") : undefined,
                          action: t("admin.removeContent"),
                          run: async () => {
                            await review(r, "remove");
                            toast(t("admin.removed"));
                          },
                        })
                      }
                    >
                      {t("admin.removeContent")}
                    </button>
                  )}
                  {r.target && who && (
                    <button
                      type="button"
                      className={`${styles.btn} ${styles.danger}`}
                      onClick={() =>
                        ask({
                          title: t("admin.banTitle", { user: who }),
                          lead: t("admin.banLead"),
                          action: t("admin.ban"),
                          run: async () => {
                            await review(r, "ban");
                            toast(t("admin.banned", { user: who }));
                          },
                        })
                      }
                    >
                      {t("admin.ban")}
                    </button>
                  )}
                </div>
              )}
            </article>
          );
        })}
      </div>
      <ListState loading={list.loading} error={list.error} empty={list.items.length === 0} emptyText={t("admin.emptyReports")} next={list.next} onMore={list.more} onRetry={list.reload} />
      {dialog}
    </>
  );
}
