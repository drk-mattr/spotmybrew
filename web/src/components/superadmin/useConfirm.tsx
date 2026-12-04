"use client";

import { useCallback, useEffect, useRef, useState, type ReactNode } from "react";
import { useT } from "@/i18n/client";
import safety from "../safety/Safety.module.css";

export type Ask = { title: string; lead?: string; action: string; danger?: boolean; run: () => Promise<void> };

// Diálogo de confirmación del superadmin (nunca window.confirm). Si la acción falla, el error del API sale en el diálogo.
export function useConfirm(): [(a: Ask) => void, ReactNode] {
  const t = useT();
  const ref = useRef<HTMLDialogElement>(null);
  const [current, setCurrent] = useState<Ask | null>(null);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);

  const ask = useCallback((a: Ask) => {
    setError(null);
    setCurrent(a);
  }, []);

  useEffect(() => {
    if (current && !ref.current?.open) ref.current?.showModal();
  }, [current]);

  async function confirm() {
    if (!current) return;
    setBusy(true);
    setError(null);
    try {
      await current.run();
      ref.current?.close();
    } catch (e) {
      setError(e instanceof Error && e.message ? e.message : t("common.tryAgain"));
    } finally {
      setBusy(false);
    }
  }

  const dialog = (
    <dialog ref={ref} className={`sheet ${safety.dialog}`} aria-label={current?.title} onClose={() => setCurrent(null)} onClick={(e) => e.target === ref.current && ref.current?.close()}>
      {current && (
        <div className={safety.form}>
          <h2 className={safety.title}>{current.title}</h2>
          {current.lead && <p className={safety.lead}>{current.lead}</p>}
          {error && <p className="error" role="alert">{error}</p>}
          <div className={safety.row2}>
            <button type="button" className="btn dark" onClick={() => ref.current?.close()}>
              {t("common.cancel")}
            </button>
            <button type="button" className={current.danger === false ? "btn" : safety.btnDanger} disabled={busy} onClick={confirm}>
              {busy ? t("common.working") : current.action}
            </button>
          </div>
        </div>
      )}
    </dialog>
  );

  return [ask, dialog];
}
