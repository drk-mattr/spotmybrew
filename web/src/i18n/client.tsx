"use client";

import { useRouter } from "next/navigation";
import { createContext, useCallback, useContext, useMemo, useState } from "react";
import { LOCALE_COOKIE, type Locale } from "./locales";
import { createT, type Messages, type T } from "./translate";

const I18nContext = createContext<T | null>(null);

// El layout raíz pasa el idioma del request y su diccionario (ya combinado con es como respaldo).
export function I18nProvider({ locale, messages, children }: { locale: Locale; messages: Messages; children: React.ReactNode }) {
  const t = useMemo(() => createT(locale, messages), [locale, messages]);
  return <I18nContext.Provider value={t}>{children}</I18nContext.Provider>;
}

// `const t = useT()` en Client Components.
export function useT(): T {
  const t = useContext(I18nContext);
  if (!t) throw new Error("useT() fuera de <I18nProvider>");
  return t;
}

export function writeLocaleCookie(code: Locale) {
  document.cookie = `${LOCALE_COOKIE}=${code}; path=/; max-age=${60 * 60 * 24 * 365}; samesite=lax`;
}

// Cambia el idioma al instante: cookie + PATCH /v1/me/settings (si hay sesión) + volver a pintar sin salir.
export function useSetLocale({ loggedIn }: { loggedIn: boolean }) {
  const router = useRouter();
  const [pending, setPending] = useState(false);
  const set = useCallback(
    async (code: Locale) => {
      setPending(true);
      writeLocaleCookie(code);
      document.documentElement.lang = code;
      if (loggedIn) {
        await fetch("/api/v1/me/settings", {
          method: "PATCH",
          headers: { Accept: "application/json", "Content-Type": "application/json" },
          body: JSON.stringify({ locale: code }),
        }).catch(() => {});
      }
      router.refresh();
      setPending(false);
    },
    [loggedIn, router],
  );
  return [set, pending] as const;
}
