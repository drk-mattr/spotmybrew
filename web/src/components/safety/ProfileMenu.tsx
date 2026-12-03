"use client";

import { useRouter } from "next/navigation";
import { useRef, useState } from "react";
import { clientApi } from "@/lib/client";
import { ADMIN, SAFETY } from "@/lib/copy";
import { useAsk } from "../admin/useAsk";
import { Dots } from "./CheckinMenu";
import ReportDialog, { type ReportDialogHandle } from "./ReportDialog";
import { toast } from "./Toaster";
import { useDismiss } from "./useDismiss";
import styles from "./Safety.module.css";

// "⋯" en el perfil de otra persona: Reportar y Bloquear / Desbloquear (bloquear pide confirmación).
// `admin`: agrega "Banear (admin)", también con confirmación.
export default function ProfileMenu({ username, blocked, admin = false }: { username: string; blocked: boolean; admin?: boolean }) {
  const router = useRouter();
  const [ask, banDialog] = useAsk();
  const ref = useRef<HTMLDetailsElement>(null);
  const report = useRef<ReportDialogHandle>(null);
  const confirm = useRef<HTMLDialogElement>(null);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  useDismiss(ref);

  async function setBlocked(value: boolean) {
    setBusy(true);
    setError(null);
    try {
      await clientApi(`/users/${encodeURIComponent(username)}/block`, { method: value ? "POST" : "DELETE" });
      confirm.current?.close();
      toast(value ? SAFETY.blockedToast(username) : SAFETY.unblockedToast(username));
      router.refresh();
    } catch (e) {
      setError(e instanceof Error ? e.message : SAFETY.failed);
      if (!value) toast(SAFETY.failed);
    } finally {
      setBusy(false);
    }
  }

  return (
    <>
      <details className={`${styles.menu} ${styles.big}`} ref={ref}>
        <summary aria-label={SAFETY.profileMenu(username)}>
          <Dots />
        </summary>
        <div className={styles.pop} onClick={() => ref.current && (ref.current.open = false)}>
          <button type="button" onClick={() => report.current?.open()}>
            {SAFETY.reportUser}
          </button>
          {blocked ? (
            <button type="button" onClick={() => setBlocked(false)} disabled={busy}>
              {SAFETY.unblock}
            </button>
          ) : (
            <button
              type="button"
              className={styles.danger}
              onClick={() => {
                setError(null);
                confirm.current?.showModal();
              }}
            >
              {SAFETY.block}
            </button>
          )}
          {admin && (
            <button
              type="button"
              className={styles.danger}
              onClick={() =>
                ask({
                  title: ADMIN.banTitle(username),
                  lead: ADMIN.banLead,
                  action: ADMIN.ban,
                  run: async () => {
                    await clientApi(`/admin/users/${encodeURIComponent(username)}/ban`, { method: "POST" });
                    toast(ADMIN.banned(username));
                    router.refresh();
                  },
                })
              }
            >
              {ADMIN.banAdmin}
            </button>
          )}
        </div>
      </details>
      {admin && banDialog}
      <ReportDialog ref={report} target={{ type: "user", id: username }} />
      <dialog
        ref={confirm}
        className={`sheet ${styles.dialog}`}
        aria-labelledby="block-title"
        onClick={(e) => e.target === confirm.current && confirm.current?.close()}
      >
        <div className={styles.form}>
          <h2 id="block-title" className={styles.title}>
            {SAFETY.blockTitle(username)}
          </h2>
          <ul className={styles.list}>
            {SAFETY.blockEffects.map((t) => (
              <li key={t}>{t}</li>
            ))}
          </ul>
          {error && <p className="error">{error}</p>}
          <div className={styles.row2}>
            <button type="button" className="btn dark" onClick={() => confirm.current?.close()}>
              {SAFETY.cancel}
            </button>
            <button type="button" className={styles.btnDanger} disabled={busy} onClick={() => setBlocked(true)}>
              {busy ? SAFETY.blocking : SAFETY.block}
            </button>
          </div>
        </div>
      </dialog>
    </>
  );
}
