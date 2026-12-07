"use client";

import { useRouter } from "next/navigation";
import { useRef, useState } from "react";
import { clientApi } from "@/lib/client";
import { useT } from "@/i18n/client";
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
  const t = useT();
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
      toast(value ? t("safety.blockedToast", { user: username }) : t("safety.unblockedToast", { user: username }));
      router.refresh();
    } catch (e) {
      setError(e instanceof Error ? e.message : t("common.tryAgain"));
      if (!value) toast(t("common.tryAgain"));
    } finally {
      setBusy(false);
    }
  }

  return (
    <>
      <details className={`${styles.menu} ${styles.big}`} ref={ref}>
        <summary aria-label={t("safety.profileMenu", { user: username })}>
          <Dots />
        </summary>
        <div className={styles.pop} onClick={() => ref.current && (ref.current.open = false)}>
          <button type="button" onClick={() => report.current?.open()}>
            {t("safety.reportUser")}
          </button>
          {blocked ? (
            <button type="button" onClick={() => setBlocked(false)} disabled={busy}>
              {t("safety.unblock")}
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
              {t("safety.block")}
            </button>
          )}
          {admin && (
            <button
              type="button"
              className={styles.danger}
              onClick={() =>
                ask({
                  title: t("admin.banTitle", { user: username }),
                  lead: t("admin.banLead"),
                  action: t("admin.ban"),
                  run: async () => {
                    await clientApi(`/admin/users/${encodeURIComponent(username)}/ban`, { method: "POST" });
                    toast(t("admin.banned", { user: username }));
                    router.refresh();
                  },
                })
              }
            >
              {t("admin.banAdmin")}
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
            {t("safety.blockTitle", { user: username })}
          </h2>
          <p className={styles.lead}>{t("safety.blockLead", { user: username })}</p>
          <ul className={styles.list}>
            {t.raw<string[]>("safety.blockEffects").map((item) => (
              <li key={item}>{item}</li>
            ))}
          </ul>
          {error && <p className="error">{error}</p>}
          <div className={styles.row2}>
            <button type="button" className="btn dark" onClick={() => confirm.current?.close()}>
              {t("common.cancel")}
            </button>
            <button type="button" className={styles.btnDanger} disabled={busy} onClick={() => setBlocked(true)}>
              {busy ? t("safety.blocking") : t("safety.block")}
            </button>
          </div>
        </div>
      </dialog>
    </>
  );
}
