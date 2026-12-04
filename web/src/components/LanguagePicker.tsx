"use client";

import { useT, useSetLocale } from "@/i18n/client";
import { isLocale, SUPPORTED_LOCALES } from "@/i18n/locales";
import { Globe } from "./Icons";
import styles from "./LanguagePicker.module.css";

// Selector de idioma. "seg": botones (onboarding en /entrar, /configuracion). "select": compacto (pie del sitio).
// Cambia cookie smb_locale + PATCH /v1/me/settings (con sesión) y vuelve a pintar sin cerrar sesión.
export default function LanguagePicker({ variant = "seg", loggedIn = false }: { variant?: "seg" | "select"; loggedIn?: boolean }) {
  const t = useT();
  const [setLocale, pending] = useSetLocale({ loggedIn });

  if (variant === "select") {
    return (
      <label className={styles.select}>
        <Globe size={14} />
        <span className="sr-only">{t("common.language")}</span>
        <select value={t.locale} disabled={pending} onChange={(e) => isLocale(e.target.value) && setLocale(e.target.value)}>
          {SUPPORTED_LOCALES.map((l) => (
            <option key={l.code} value={l.code} lang={l.code}>
              {l.name}
            </option>
          ))}
        </select>
      </label>
    );
  }

  return (
    <div className={styles.seg} role="group" aria-label={t("common.language")}>
      {SUPPORTED_LOCALES.map((l) => (
        <button key={l.code} type="button" lang={l.code} aria-pressed={t.locale === l.code} disabled={pending} onClick={() => t.locale !== l.code && setLocale(l.code)}>
          {l.name}
        </button>
      ))}
    </div>
  );
}
