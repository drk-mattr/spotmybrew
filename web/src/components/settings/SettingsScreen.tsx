"use client";

import Link from "next/link";
import { useRouter } from "next/navigation";
import { useRef, useState } from "react";
import { useT } from "@/i18n/client";
import { clientApi } from "@/lib/client";
import type { PushKind, Settings } from "@/lib/types";
import LanguagePicker from "../LanguagePicker";
import { Arrow, Bell } from "../Icons";
import DeleteAccount from "../safety/DeleteAccount";
import { toast } from "../safety/Toaster";
import styles from "./Settings.module.css";

export const PUSH_KINDS: PushKind[] = ["message", "follow", "invite_joined", "like", "comment", "repost", "friend_post", "claim"];

function Switch({ checked, disabled, onChange, labelledBy, describedBy }: { checked: boolean; disabled?: boolean; onChange: (v: boolean) => void; labelledBy: string; describedBy?: string }) {
  return (
    <span className={styles.switch}>
      <input type="checkbox" role="switch" checked={checked} disabled={disabled} onChange={(e) => onChange(e.target.checked)} aria-labelledby={labelledBy} aria-describedby={describedBy} />
      <span aria-hidden="true" />
    </span>
  );
}

// Fila con switch: toda la fila es clicable (label envuelve el input).
function ToggleRow({ id, title, hint, checked, disabled, onChange }: { id: string; title: string; hint?: string; checked: boolean; disabled?: boolean; onChange: (v: boolean) => void }) {
  return (
    <label className={styles.row}>
      <span className={styles.rowText}>
        <b id={`${id}-label`}>{title}</b>
        {hint && <span id={`${id}-hint`}>{hint}</span>}
      </span>
      <Switch checked={checked} disabled={disabled} onChange={onChange} labelledBy={`${id}-label`} describedBy={hint ? `${id}-hint` : undefined} />
    </label>
  );
}

// Configuración: cada cambio se guarda al instante con PATCH /v1/me/settings (parcial); si falla, regresa.
export default function SettingsScreen({ initial, email, username }: { initial: Settings; email: string; username: string | null }) {
  const t = useT();
  const router = useRouter();
  const [settings, setSettings] = useState(initial);
  const pending = useRef(0);
  const [busy, setBusy] = useState<string | null>(null);

  async function save(patch: Partial<Settings>, key: string, revert: Settings) {
    pending.current++;
    setBusy(key);
    try {
      const res = await clientApi<Partial<Settings> | undefined>("/me/settings", { method: "PATCH", body: JSON.stringify(patch) });
      if (res && typeof res === "object" && "push" in res && res.push) setSettings((s) => ({ ...s, ...res, push: { ...s.push, ...res.push } }));
      toast(t("settings.saved"));
    } catch (e) {
      setSettings(revert);
      toast(e instanceof Error && e.message ? e.message : t("settings.failed"));
    } finally {
      if (--pending.current === 0) setBusy(null);
    }
  }

  function setPush(kind: PushKind, on: boolean) {
    const before = settings;
    setSettings({ ...settings, push: { ...settings.push, [kind]: on } });
    save({ push: { [kind]: on } }, `push.${kind}`, before);
  }

  function setComments(on: boolean) {
    const before = settings;
    setSettings({ ...settings, comments_enabled: on });
    save({ comments_enabled: on }, "comments", before);
  }

  async function logout() {
    await fetch("/api/session", { method: "DELETE" });
    router.replace("/");
    router.refresh();
  }

  return (
    <main className={styles.page}>
      <div>
        <h1 className={styles.title}>{t("settings.title")}</h1>
        <p className={styles.sub}>{t("settings.lead")}</p>
      </div>

      <section className={styles.section} aria-labelledby="set-lang">
        <h2 id="set-lang">{t("settings.language")}</h2>
        <div className={styles.card}>
          <div className={styles.langRow}>
            <span className={styles.rowText}>
              <b>{t("settings.languageTitle")}</b>
              <span>{t("settings.languageHint")}</span>
            </span>
            <LanguagePicker loggedIn />
          </div>
        </div>
      </section>

      <section className={styles.section} aria-labelledby="set-notif">
        <h2 id="set-notif">{t("settings.notifications")}</h2>
        <div className={styles.card}>
          {PUSH_KINDS.map((k) => (
            <ToggleRow key={k} id={`push-${k}`} title={t(`settings.push.${k}`)} checked={settings.push[k] !== false} disabled={busy === `push.${k}`} onChange={(on) => setPush(k, on)} />
          ))}
        </div>
        <p className={styles.note}>
          <Bell size={15} />
          {t("settings.pushNote")}
        </p>
      </section>

      <section className={styles.section} aria-labelledby="set-privacy">
        <h2 id="set-privacy">{t("settings.privacy")}</h2>
        <div className={styles.card}>
          <ToggleRow
            id="comments"
            title={t("settings.commentsTitle")}
            hint={settings.comments_enabled ? t("settings.commentsOn") : t("settings.commentsOff")}
            checked={settings.comments_enabled}
            disabled={busy === "comments"}
            onChange={setComments}
          />
        </div>
      </section>

      <section className={styles.section} aria-labelledby="set-account">
        <h2 id="set-account">{t("settings.account")}</h2>
        <div className={`${styles.card} ${styles.links}`}>
          <div className={styles.who}>
            {username && <b>@{username}</b>}
            <span>{email}</span>
          </div>
          <Link href="/perfil">
            {t("settings.editProfile")}
            <Arrow size={16} />
          </Link>
          <button type="button" onClick={logout}>
            {t("settings.logout")}
          </button>
        </div>
        <div className={`${styles.card} ${styles.links}`}>
          <Link href="/privacidad">
            {t("legal.privacy")}
            <Arrow size={16} />
          </Link>
          <Link href="/terminos">
            {t("legal.terms")}
            <Arrow size={16} />
          </Link>
          <Link href="/soporte">
            {t("legal.support")}
            <Arrow size={16} />
          </Link>
        </div>
        <DeleteAccount />
      </section>
    </main>
  );
}
