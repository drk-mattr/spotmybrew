"use client";

import Link from "next/link";
import { useRef, useState } from "react";
import { clientApi } from "@/lib/client";
import { ADMIN, SAFETY } from "@/lib/copy";
import type { Claim, ClaimStatus } from "@/lib/types";
import { toast } from "../safety/Toaster";
import safety from "../safety/Safety.module.css";
import { fmtDate, ListState, Seg } from "./Common";
import { usePaged } from "./usePaged";
import styles from "./Admin.module.css";

// Reclamos de lugares: pendientes / aprobados / rechazados. Aprobar directo; Rechazar pide motivo (opcional).
export default function Claims() {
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
      toast(ADMIN.approved1);
    } catch (e) {
      toast(e instanceof Error ? e.message : SAFETY.failed);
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
      toast(ADMIN.rejected1);
    } catch (e) {
      setError(e instanceof Error ? e.message : SAFETY.failed);
    } finally {
      setBusy(null);
    }
  }

  return (
    <>
      <div className={styles.bar}>
        <Seg
          label="Estado"
          value={status}
          onChange={setStatus}
          options={[
            { value: "pending", label: ADMIN.pending },
            { value: "approved", label: ADMIN.approved },
            { value: "rejected", label: ADMIN.rejected },
          ]}
        />
      </div>
      <div className={styles.list}>
        {list.items.map((c) => (
          <article key={c.id} className={styles.item}>
            <div className={styles.main}>
              <span className={styles.line}>
                <Link href={`/cafeterias/${c.cafe.id}`}>{c.cafe.name}</Link>
                {c.status === "approved" && <span className={`${styles.tag} ${styles.green}`}>{ADMIN.approved}</span>}
                {c.status === "rejected" && <span className={`${styles.tag} ${styles.red}`}>{ADMIN.rejected}</span>}
              </span>
              <span className={styles.sub}>{[c.cafe.address, c.cafe.city_name].filter(Boolean).join(" · ")}</span>
              <span className={styles.line}>
                {c.user?.username ? <Link href={`/u/${c.user.username}`}>@{c.user.username}</Link> : <b>{c.user?.display_name ?? "Alguien"}</b>}
                {c.role && <span className={styles.tag}>{c.role}</span>}
              </span>
              <span className={styles.sub}>
                {c.user?.email && <a href={`mailto:${c.user.email}`}>{c.user.email}</a>}
                {c.contact_phone && <a href={`tel:${c.contact_phone.replace(/[^\d+]/g, "")}`}>{c.contact_phone}</a>}
                <time dateTime={c.created_at}>{fmtDate(c.created_at)}</time>
              </span>
              {c.message && <p className={styles.quote}>{c.message}</p>}
              {c.reject_reason && <span className={styles.sub}>Motivo: {c.reject_reason}</span>}
            </div>
            {c.status === "pending" && (
              <div className={styles.actions}>
                <button type="button" className={`${styles.btn} ${styles.primary}`} disabled={busy === c.id} onClick={() => approve(c)}>
                  {ADMIN.approve}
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
                  {ADMIN.reject}
                </button>
              </div>
            )}
          </article>
        ))}
      </div>
      <ListState loading={list.loading} error={list.error} empty={list.items.length === 0} emptyText={ADMIN.emptyClaims} next={list.next} onMore={list.more} onRetry={list.reload} />
      <dialog ref={rejectRef} className={`sheet ${safety.dialog}`} aria-labelledby="reject-title" onClick={(e) => e.target === rejectRef.current && rejectRef.current?.close()}>
        <form
          className={safety.form}
          onSubmit={(e) => {
            e.preventDefault();
            reject();
          }}
        >
          <h2 id="reject-title" className={safety.title}>
            {ADMIN.rejectTitle}
          </h2>
          <p className={safety.lead}>
            {rejecting?.cafe.name} · {ADMIN.rejectLead}
          </p>
          <label className="field">
            {ADMIN.rejectReason}
            <textarea className={safety.textarea} maxLength={300} value={reason} onChange={(e) => setReason(e.target.value)} />
          </label>
          {error && <p className="error">{error}</p>}
          <div className={safety.row2}>
            <button type="button" className="btn dark" onClick={() => rejectRef.current?.close()}>
              {SAFETY.cancel}
            </button>
            <button className={safety.btnDanger} disabled={busy != null}>
              {busy != null ? ADMIN.working : ADMIN.reject}
            </button>
          </div>
        </form>
      </dialog>
    </>
  );
}
