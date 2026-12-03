"use client";

import Link from "next/link";
import { useState } from "react";
import { clientApi } from "@/lib/client";
import { ADMIN, SAFETY } from "@/lib/copy";
import { rating } from "@/lib/format";
import type { AdminReport, AdminUser, Checkin } from "@/lib/types";
import Avatar from "../Avatar";
import { toast } from "../safety/Toaster";
import { fmtDate, ListState, Seg } from "./Common";
import { useAsk } from "./useAsk";
import { usePaged } from "./usePaged";
import styles from "./Admin.module.css";

type Status = "open" | "reviewed";
const reasonLabel = (r: string) => (SAFETY.reasons as Record<string, { label: string }>)[r]?.label ?? r;

function Target({ report }: { report: AdminReport }) {
  if (!report.target) return <p className={styles.sub}>{ADMIN.gone}</p>;
  if (report.target_type === "checkin") {
    const c = report.target as Checkin;
    return (
      <div className={styles.target}>
        {c.photo_url && (
          <a href={c.photo_url} target="_blank" rel="noreferrer" className={styles.thumb}>
            {/* eslint-disable-next-line @next/next/no-img-element */}
            <img src={c.photo_url} alt="Foto del check-in" />
          </a>
        )}
        <div className={styles.main}>
          <span className={styles.line}>
            {c.user?.username ? <Link href={`/u/${c.user.username}`}>@{c.user.username}</Link> : <b>Alguien</b>} en{" "}
            <Link href={`/cafeterias/${c.cafe.id}?checkin=${c.id}`}>{c.cafe.name}</Link>
            <span style={{ color: "var(--star)", fontWeight: 700 }}>★ {rating(c.rating)}</span>
          </span>
          {c.drink && <span className={styles.sub}>{c.drink}</span>}
          {c.note && <p className={styles.quote}>{c.note}</p>}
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
          <span>{u.checkins_count} check-ins</span>
        </span>
      </div>
    </div>
  );
}

// Reportes abiertos / revisados con acciones Descartar · Borrar contenido · Banear.
export default function Reports() {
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
      toast(ADMIN.dismissed);
    } catch (e) {
      toast(e instanceof Error ? e.message : SAFETY.failed);
    } finally {
      setBusy(null);
    }
  }

  const author = (r: AdminReport) =>
    r.target_type === "user" ? (r.target as AdminUser | null)?.username : (r.target as Checkin | null)?.user?.username;

  return (
    <>
      <div className={styles.bar}>
        <Seg
          label="Estado"
          value={status}
          onChange={setStatus}
          options={[
            { value: "open", label: ADMIN.open },
            { value: "reviewed", label: ADMIN.reviewed },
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
                  <span className={`${styles.tag} ${styles.red}`}>{reasonLabel(r.reason)}</span>
                  <span className={styles.tag}>{r.target_type === "checkin" ? "Check-in" : "Usuario"}</span>
                  {r.reports_count > 1 && <span className={`${styles.tag} ${styles.amber}`}>{ADMIN.reportsCount(r.reports_count)}</span>}
                </span>
                <span className={styles.sub}>
                  <span>
                    {ADMIN.reportedBy}{" "}
                    {r.reporter?.username ? <Link href={`/u/${r.reporter.username}`}>@{r.reporter.username}</Link> : "alguien"}
                  </span>
                  <time dateTime={r.created_at}>{fmtDate(r.created_at)}</time>
                  {r.reviewed_at && <span>Revisado {fmtDate(r.reviewed_at)}</span>}
                </span>
                {r.details && <p className={styles.quote}>“{r.details}”</p>}
                <Target report={r} />
              </div>
              {status === "open" && (
                <div className={styles.actions}>
                  <button type="button" className={styles.btn} disabled={busy === r.id} onClick={() => dismiss(r)}>
                    {ADMIN.dismiss}
                  </button>
                  {r.target_type === "checkin" && r.target && (
                    <button
                      type="button"
                      className={`${styles.btn} ${styles.danger}`}
                      onClick={() =>
                        ask({
                          title: ADMIN.removeTitle,
                          lead: ADMIN.removeLead,
                          action: ADMIN.removeContent,
                          run: async () => {
                            await review(r, "remove");
                            toast(ADMIN.removed);
                          },
                        })
                      }
                    >
                      {ADMIN.removeContent}
                    </button>
                  )}
                  {r.target && who && (
                    <button
                      type="button"
                      className={`${styles.btn} ${styles.danger}`}
                      onClick={() =>
                        ask({
                          title: ADMIN.banTitle(who),
                          lead: ADMIN.banLead,
                          action: ADMIN.ban,
                          run: async () => {
                            await review(r, "ban");
                            toast(ADMIN.banned(who));
                          },
                        })
                      }
                    >
                      {ADMIN.ban}
                    </button>
                  )}
                </div>
              )}
            </article>
          );
        })}
      </div>
      <ListState loading={list.loading} error={list.error} empty={list.items.length === 0} emptyText={ADMIN.emptyReports} next={list.next} onMore={list.more} onRetry={list.reload} />
      {dialog}
    </>
  );
}
