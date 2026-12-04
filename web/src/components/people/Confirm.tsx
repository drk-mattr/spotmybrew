"use client";

import { forwardRef, useImperativeHandle, useRef, useState } from "react";
import { useT } from "@/i18n/client";
import styles from "../safety/Safety.module.css";

export type ConfirmHandle = { open: () => void };

// Confirmación (hoja abajo en móvil, centrada en escritorio). `onConfirm` cierra al terminar; si falla, muestra el error.
const Confirm = forwardRef<
  ConfirmHandle,
  { title: string; lead?: string; items?: string[]; action: string; busyLabel?: string; danger?: boolean; onConfirm: () => Promise<void> }
>(function Confirm({ title, lead, items, action, busyLabel, danger = true, onConfirm }, handle) {
  const t = useT();
  const ref = useRef<HTMLDialogElement>(null);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);

  useImperativeHandle(handle, () => ({
    open() {
      setError(null);
      ref.current?.showModal();
    },
  }));

  async function confirm() {
    setBusy(true);
    setError(null);
    try {
      await onConfirm();
      ref.current?.close();
    } catch (e) {
      setError(e instanceof Error ? e.message : t("common.tryAgain"));
    } finally {
      setBusy(false);
    }
  }

  return (
    <dialog ref={ref} className={`sheet ${styles.dialog}`} aria-label={title} onClick={(e) => e.target === ref.current && ref.current?.close()}>
      <div className={styles.form}>
        <h2 className={styles.title}>{title}</h2>
        {lead && <p className={styles.lead}>{lead}</p>}
        {items && (
          <ul className={styles.list}>
            {items.map((item) => (
              <li key={item}>{item}</li>
            ))}
          </ul>
        )}
        {error && <p className="error">{error}</p>}
        <div className={styles.row2}>
          <button type="button" className="btn dark" onClick={() => ref.current?.close()}>
            {t("common.cancel")}
          </button>
          <button type="button" className={danger ? styles.btnDanger : "btn"} disabled={busy} onClick={confirm}>
            {busy && busyLabel ? busyLabel : action}
          </button>
        </div>
      </div>
    </dialog>
  );
});

export default Confirm;
