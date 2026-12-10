"use client";

import Link from "next/link";
import { useRef, useState } from "react";
import { clientApi } from "@/lib/client";
import { useT } from "@/i18n/client";
import { OWNER_ROLES } from "@/lib/copy";
import type { Claim, ClaimStatus } from "@/lib/types";
import { cafeHref } from "@/lib/links";
import { toast } from "../safety/Toaster";
import safety from "../safety/Safety.module.css";
import { dateTime, ListState, Seg } from "./Common";
import { usePaged } from "./usePaged";
import styles from "./Admin.module.css";

// Reclamos de lugares: pendientes / aprobados / rechazados. Aprobar directo; Rechazar pide motivo (opcional).
export default function Claims() {
  const t = useT();
  const [status, setStatus] = useState<ClaimStatus>("pending");
  const list = usePaged<Claim>(`/admin/claims?status=${status}`);
  const [busy, setBusy] = useState<number | null>(null);
  const rejectRef = useRef<HTMLDialogElement>(null);
  const [rejecting, setRejecting] = useState<Claim | null>(null);
  const [reason, setReason] = useState("");
  const [error, setError] = useState<string | null>(null);

  async function approve(c: Claim) {
    setBusy(c.id);
    try {
      await clientApi<Claim>(`/admin/claims/${c.id}/approve`, { method: "POST" });
      list.remove(c.id);
      toast(t("admin.approved1"));
    } catch (e) {
      toast(e instanceof Error ? e.message : t("common.tryAgain"));
    } finally {
      setBusy(null);
    }
  }

  async function reject() {
    if (!rejecting) return;
    setBusy(rejecting.id);
    setError(null);
    try {
      await clientApi<Claim>(`/admin/claims/${rejecting.id}/reject`, { method: "POST", body: JSON.stringify({ reason: reason.trim() || undefined }) });
      list.remove(rejecting.id);
      rejectRef.current?.close();
      toast(t("admin.rejected1"));
    } catch (e) {
      setError(e instanceof Error ? e.message : t("common.tryAgain"));
    } finally {
      setBusy(null);
    }
  }

  return (
    <>
      <div className={styles.bar}>
        <Seg
          label={t("adminUi.status")}
          value={status}
          onChange={setStatus}
          options={[
            { value: "pending", label: t("admin.pending") },
            { value: "approved", label: t("admin.approved") },
            { value: "rejected", label: t("admin.rejected") },
          ]}
        />
      </div>
      <div className={styles.list}>
        {list.items.map((c) => (
          <article key={c.id} className={styles.item}>
            <div className={styles.main}>
              <span className={styles.line}>
                <Link href={cafeHref(c.cafe)}>{c.cafe.name}</Link>
                {c.status === "approved" && <span className={`${styles.tag} ${styles.green}`}>{t("admin.approved")}</span>}
                {c.status === "rejected" && <span className={`${styles.tag} ${styles.red}`}>{t("admin.rejected")}</span>}
              </span>
              <span className={styles.sub}>{[c.cafe.address, c.cafe.city_name].filter(Boolean).join(" · ")}</span>
              <span className={styles.line}>
                {c.user?.username ? <Link href={`/u/${c.user.username}`}>@{c.user.username}</Link> : <b>{c.user?.display_name ?? t("common.someone")}</b>}
                {c.role && <span className={styles.tag}>{(OWNER_ROLES as readonly string[]).includes(c.role) ? t(`owner.roles.${c.role as (typeof OWNER_ROLES)[number]}`) : c.role}</span>}
              </span>
              <span className={styles.sub}>
                {c.user?.email && <a href={`mailto:${c.user.email}`}>{c.user.email}</a>}
                {c.contact_phone && <a href={`tel:${c.contact_phone.replace(/[^\d+]/g, "")}`}>{c.contact_phone}</a>}
                <time dateTime={c.created_at}>{dateTime(c.created_at, t)}</time>
              </span>
              {c.message && <p className={styles.quote}>{c.message}</p>}
              {c.reject_reason && <span className={styles.sub}>Motivo: {c.reject_reason}</span>}
            </div>
            {c.status === "pending" && (
              <div className={styles.actions}>
                <button type="button" className={`${styles.btn} ${styles.primary}`} disabled={busy === c.id} onClick={() => approve(c)}>
                  {t("admin.approve")}
                </button>
                <button
                  type="button"
                  className={`${styles.btn} ${styles.danger}`}
                  disabled={busy === c.id}
                  onClick={() => {
                    setRejecting(c);
                    setReason("");
                    setError(null);
                    rejectRef.current?.showModal();
                  }}
                >
                  {t("admin.reject")}
                </button>
              </div>
            )}
          </article>
        ))}
      </div>
      <ListState loading={list.loading} error={list.error} empty={list.items.length === 0} emptyText={t("admin.emptyClaims")} next={list.next} onMore={list.more} onRetry={list.reload} />
      <dialog ref={rejectRef} className={`sheet ${safety.dialog}`} aria-labelledby="reject-title" onClick={(e) => e.target === rejectRef.current && rejectRef.current?.close()}>
        <form
          className={safety.form}
          onSubmit={(e) => {
            e.preventDefault();
            reject();
          }}
        >
          <h2 id="reject-title" className={safety.title}>
            {t("admin.rejectTitle")}
          </h2>
          <p className={safety.lead}>
            {rejecting?.cafe.name} · {t("admin.rejectLead")}
          </p>
          <label className="field">
            {t("admin.rejectReason")}
            <textarea className={safety.textarea} maxLength={300} value={reason} onChange={(e) => setReason(e.target.value)} />
          </label>
          {error && <p className="error">{error}</p>}
          <div className={safety.row2}>
            <button type="button" className="btn dark" onClick={() => rejectRef.current?.close()}>
              {t("common.cancel")}
            </button>
            <button className={safety.btnDanger} disabled={busy != null}>
              {busy != null ? t("common.working") : t("admin.reject")}
            </button>
          </div>
        </form>
      </dialog>
    </>
  );
}
