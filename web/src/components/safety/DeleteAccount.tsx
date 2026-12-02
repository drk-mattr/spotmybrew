"use client";

import { useRouter } from "next/navigation";
import { useRef, useState } from "react";
import { clientApi } from "@/lib/client";
import { SAFETY } from "@/lib/copy";
import { toast } from "./Toaster";
import styles from "./Safety.module.css";

const WORD = "ELIMINAR";

// Zona de peligro dentro de "Editar perfil": borra la cuenta para siempre tras escribir ELIMINAR.
export default function DeleteAccount() {
  const router = useRouter();
  const dialog = useRef<HTMLDialogElement>(null);
  const [value, setValue] = useState("");
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);

  async function destroy() {
    setBusy(true);
    setError(null);
    try {
      await clientApi("/me", { method: "DELETE", body: JSON.stringify({ confirm: WORD }) });
      await fetch("/api/session", { method: "DELETE" }).catch(() => {});
      dialog.current?.close();
      toast(SAFETY.deletedToast, { afterReload: true });
      router.replace("/");
      router.refresh();
    } catch (e) {
      setError(e instanceof Error ? e.message : SAFETY.failed);
      setBusy(false);
    }
  }

  return (
    <>
      <section className={styles.zone} aria-labelledby="danger-title">
        <h3 id="danger-title">{SAFETY.dangerZone}</h3>
        <p>{SAFETY.deleteLead}</p>
        <button
          type="button"
          className={styles.btnDanger}
          onClick={() => {
            setValue("");
            setError(null);
            dialog.current?.showModal();
          }}
        >
          {SAFETY.deleteAccount}
        </button>
      </section>
      <dialog
        ref={dialog}
        className={`sheet ${styles.dialog}`}
        aria-labelledby="delete-title"
        onClick={(e) => e.target === dialog.current && !busy && dialog.current?.close()}
      >
        <form
          className={styles.form}
          onSubmit={(e) => {
            e.preventDefault();
            if (value === WORD) destroy();
          }}
        >
          <h2 id="delete-title" className={styles.title}>
            {SAFETY.deleteTitle}
          </h2>
          <p className={styles.lead}>{SAFETY.deleteWhat}</p>
          <ul className={styles.list}>
            {SAFETY.deleteItems.map((t) => (
              <li key={t}>{t}</li>
            ))}
          </ul>
          <p className={styles.lead}>{SAFETY.deleteKeeps}</p>
          <label className="field">
            {SAFETY.deleteType(WORD)}
            <input
              className="input"
              autoCapitalize="characters"
              autoCorrect="off"
              autoComplete="off"
              spellCheck={false}
              value={value}
              onChange={(e) => setValue(e.target.value.toUpperCase())}
              placeholder={WORD}
              aria-describedby="delete-title"
            />
          </label>
          {error && <p className="error">{error}</p>}
          <div className={styles.row2}>
            <button type="button" className="btn dark" disabled={busy} onClick={() => dialog.current?.close()}>
              {SAFETY.cancel}
            </button>
            <button className={styles.btnDanger} disabled={value !== WORD || busy}>
              {busy ? SAFETY.deleting : SAFETY.deleteForever}
            </button>
          </div>
        </form>
      </dialog>
    </>
  );
}
