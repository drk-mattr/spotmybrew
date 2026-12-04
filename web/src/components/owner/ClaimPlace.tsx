"use client";

import Link from "next/link";
import { useRouter } from "next/navigation";
import { useRef, useState } from "react";
import { clientApi } from "@/lib/client";
import { OWNER_ROLES } from "@/lib/copy";
import { useT } from "@/i18n/client";
import { loginHref } from "@/lib/links";
import type { Claim, ClaimStatus } from "@/lib/types";
import { toast } from "../safety/Toaster";
import styles from "../safety/Safety.module.css";

// "¿Es tu lugar? Reclámalo": botón discreto si el lugar no tiene dueño y no tienes una solicitud abierta.
// Con solicitud pendiente: "Solicitud en revisión". Sin sesión lleva a entrar y regresa a la ficha.
export default function ClaimPlace({ cafe, loggedIn, myClaim }: { cafe: { id: number; name: string }; loggedIn: boolean; myClaim?: ClaimStatus | null }) {
  const router = useRouter();
  const t = useT();
  const dialog = useRef<HTMLDialogElement>(null);
  const [role, setRole] = useState<string>(OWNER_ROLES[0]);
  const [phone, setPhone] = useState("");
  const [message, setMessage] = useState("");
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [sent, setSent] = useState(false);

  if (myClaim === "pending" || sent) {
    return (
      <div className="claim-note" role="status">
        <b>{t("owner.pending")}</b>
        <span>{t("owner.pendingHint")}</span>
      </div>
    );
  }
  if (myClaim === "approved") return null;

  if (!loggedIn) {
    return (
      <Link href={loginHref(`/cafeterias/${cafe.id}`)} className="claim-link">
        {t("owner.claimCta")}
      </Link>
    );
  }

  async function submit() {
    setBusy(true);
    setError(null);
    try {
      await clientApi<Claim>(`/cafes/${cafe.id}/claim`, {
        method: "POST",
        body: JSON.stringify({ role, contact_phone: phone.trim(), message: message.trim() }),
      });
      dialog.current?.close();
      setSent(true);
      toast(t("owner.sent"));
      router.refresh();
    } catch (e) {
      setError(e instanceof Error ? e.message : t("common.tryAgain"));
    } finally {
      setBusy(false);
    }
  }

  return (
    <>
      <button
        type="button"
        className="claim-link"
        onClick={() => {
          setError(null);
          dialog.current?.showModal();
        }}
      >
        {t("owner.claimCta")}
      </button>
      <dialog ref={dialog} className={`sheet ${styles.dialog}`} aria-labelledby="claim-title" onClick={(e) => e.target === dialog.current && dialog.current?.close()}>
        <form
          className={styles.form}
          onSubmit={(e) => {
            e.preventDefault();
            submit();
          }}
        >
          <h2 id="claim-title" className={styles.title}>
            {t("owner.claimTitle", { name: cafe.name })}
          </h2>
          <p className={styles.lead}>{t("owner.claimLead")}</p>
          <fieldset className="seg" aria-label={t("owner.role")}>
            <legend className="field-legend">{t("owner.role")}</legend>
            {OWNER_ROLES.map((r) => (
              <label key={r}>
                <input type="radio" name="role" value={r} checked={role === r} onChange={() => setRole(r)} />
                <span>{t(`owner.roles.${r}`)}</span>
              </label>
            ))}
          </fieldset>
          <label className="field">
            {t("owner.phone")}
            <input className="input" type="tel" inputMode="tel" autoComplete="tel" maxLength={30} required value={phone} onChange={(e) => setPhone(e.target.value)} placeholder={t("owner.phonePlaceholder")} />
          </label>
          <label className="field">
            {t("owner.message")}
            <textarea className={styles.textarea} maxLength={500} value={message} onChange={(e) => setMessage(e.target.value)} placeholder={t("owner.messagePlaceholder")} />
          </label>
          {error && <p className="error">{error}</p>}
          <div className={styles.row2}>
            <button type="button" className="btn dark" onClick={() => dialog.current?.close()}>
              {t("common.cancel")}
            </button>
            <button className="btn" disabled={busy || phone.trim().length < 7}>
              {busy ? t("owner.sending") : t("owner.send")}
            </button>
          </div>
        </form>
      </dialog>
    </>
  );
}
