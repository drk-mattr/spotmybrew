"use client";

import { useRouter } from "next/navigation";
import { useRef, useState } from "react";
import { clientApi } from "@/lib/client";
import { useT } from "@/i18n/client";
import { toast } from "./Toaster";
import styles from "./Safety.module.css";

// Zona de peligro (Editar perfil, /configuracion): borra la cuenta para siempre tras escribir la palabra del idioma (ELIMINAR / DELETE).
// Al API siempre se le manda "ELIMINAR" (lo que pide el contrato).
const API_WORD = "ELIMINAR";
export default function DeleteAccount() {
  const router = useRouter();
  const t = useT();
  const WORD = t("safety.deleteWord");
  const dialog = useRef<HTMLDialogElement>(null);
  const [value, setValue] = useState("");
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);

  async function destroy() {
    setBusy(true);
    setError(null);
    try {
      await clientApi("/me", { method: "DELETE", body: JSON.stringify({ confirm: API_WORD }) });
      await fetch("/api/session", { method: "DELETE" }).catch(() => {});
      dialog.current?.close();
      toast(t("safety.deletedToast"), { afterReload: true });
      router.replace("/");
      router.refresh();
    } catch (e) {
      setError(e instanceof Error ? e.message : t("common.tryAgain"));
      setBusy(false);
    }
  }

  return (
    <>
      <section className={styles.zone} aria-labelledby="danger-title">
        <h3 id="danger-title">{t("safety.dangerZone")}</h3>
        <p>{t("safety.deleteLead")}</p>
        <button
          type="button"
          className={styles.btnDanger}
          onClick={() => {
            setValue("");
            setError(null);
            dialog.current?.showModal();
          }}
        >
          {t("safety.deleteAccount")}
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
            {t("safety.deleteTitle")}
          </h2>
          <p className={styles.lead}>{t("safety.deleteWhat")}</p>
          <ul className={styles.list}>
            {t.raw<string[]>("safety.deleteItems").map((item) => (
              <li key={item}>{item}</li>
            ))}
          </ul>
          <p className={styles.lead}>{t("safety.deleteKeeps")}</p>
          <label className="field">
            {t("safety.deleteType", { word: WORD })}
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
              {t("common.cancel")}
            </button>
            <button className={styles.btnDanger} disabled={value !== WORD || busy}>
              {busy ? t("safety.deleting") : t("safety.deleteForever")}
            </button>
          </div>
        </form>
      </dialog>
    </>
  );
}
