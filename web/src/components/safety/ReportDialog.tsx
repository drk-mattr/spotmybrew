"use client";

import { forwardRef, useImperativeHandle, useRef, useState } from "react";
import { clientApi } from "@/lib/client";
import { useT } from "@/i18n/client";
import { toast } from "./Toaster";
import styles from "./Safety.module.css";

export type ReportTarget = { type: "checkin" | "user" | "comment" | "message"; id: number | string };
export type ReportDialogHandle = { open: () => void };

const REASONS = ["spam", "ofensivo", "inapropiado", "otro"] as const;

// Hoja para reportar un check-in, un usuario, un comentario o un mensaje del chat: motivo + detalles opcionales.
const ReportDialog = forwardRef<ReportDialogHandle, { target: ReportTarget }>(function ReportDialog({ target }, ref) {
  const t = useT();
  const dialog = useRef<HTMLDialogElement>(null);
  const [reason, setReason] = useState<(typeof REASONS)[number] | null>(null);
  const [details, setDetails] = useState("");
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);

  useImperativeHandle(ref, () => ({
    open: () => {
      setReason(null);
      setDetails("");
      setError(null);
      dialog.current?.showModal();
    },
  }));

  async function submit() {
    if (!reason) return;
    setBusy(true);
    setError(null);
    try {
      await clientApi("/reports", {
        method: "POST",
        body: JSON.stringify({ target_type: target.type, target_id: target.id, reason, details: details.trim() || undefined }),
      });
      dialog.current?.close();
      toast(t("safety.reported"));
    } catch (e) {
      setError(e instanceof Error ? e.message : t("common.tryAgain"));
    } finally {
      setBusy(false);
    }
  }

  const title = t(
    target.type === "checkin" ? "safety.reportCheckinTitle" : target.type === "comment" ? "safety.reportCommentTitle" : target.type === "message" ? "safety.reportMessageTitle" : "safety.reportUserTitle",
  );

  return (
    <dialog
      ref={dialog}
      className={`sheet ${styles.dialog}`}
      aria-labelledby={`report-title-${target.type}-${target.id}`}
      onClick={(e) => e.target === dialog.current && dialog.current?.close()}
    >
      <form
        className={styles.form}
        onSubmit={(e) => {
          e.preventDefault();
          submit();
        }}
      >
        <h2 id={`report-title-${target.type}-${target.id}`} className={styles.title}>
          {title}
        </h2>
        <p className={styles.lead}>{t("safety.reportLead")}</p>
        <fieldset className={styles.reasons}>
          <legend className="sr-only">{t("safety.reasonLegend")}</legend>
          {REASONS.map((r) => (
            <label key={r} className={styles.reason}>
              <input type="radio" name="reason" value={r} checked={reason === r} onChange={() => setReason(r)} />
              <span>
                <b>{t(`safety.reasons.${r}.label`)}</b>
                <span className={styles.hint}>{t(`safety.reasons.${r}.hint`)}</span>
              </span>
            </label>
          ))}
        </fieldset>
        <label className="field">
          {t("safety.detailsLabel")}
          <textarea className={styles.textarea} maxLength={500} value={details} onChange={(e) => setDetails(e.target.value)} placeholder={t("safety.detailsPlaceholder")} />
        </label>
        {error && <p className="error">{error}</p>}
        <div className={styles.row2}>
          <button type="button" className="btn dark" onClick={() => dialog.current?.close()}>
            {t("common.cancel")}
          </button>
          <button className="btn" disabled={!reason || busy}>
            {busy ? t("safety.sending") : t("safety.send")}
          </button>
        </div>
      </form>
    </dialog>
  );
});

export default ReportDialog;
