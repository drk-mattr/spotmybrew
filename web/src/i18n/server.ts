import "server-only";
import { cookies, headers } from "next/headers";
import { cache } from "react";
import { getViewer } from "@/lib/viewer";
import { DEFAULT_LOCALE, fromAcceptLanguage, isLocale, LOCALE_COOKIE, type Locale } from "./locales";
import { getMessages } from "./messages";
import { createT } from "./translate";

// Idioma del request: cookie smb_locale → el que guardó el usuario (GET /v1/me) → Accept-Language → es.
export const getLocale = cache(async (): Promise<Locale> => {
  const fromCookie = (await cookies()).get(LOCALE_COOKIE)?.value;
  if (isLocale(fromCookie)) return fromCookie;
  const me = await getViewer();
  if (isLocale(me?.locale)) return me.locale;
  return fromAcceptLanguage((await headers()).get("accept-language")) ?? DEFAULT_LOCALE;
});

// `const t = await getT()` en Server Components, generateMetadata y Route Handlers.
export const getT = cache(async () => createT(await getLocale(), getMessages(await getLocale())));
