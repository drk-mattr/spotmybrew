// Idiomas del sitio. Agregar uno = agregar src/messages/<code>.json y una entrada aquí (y en messages.ts).
// Se puede importar desde servidor y cliente.
export const SUPPORTED_LOCALES = [
  { code: "es", name: "Español", intl: "es-MX", og: "es_MX" },
  { code: "en", name: "English", intl: "en-US", og: "en_US" },
] as const;

export type Locale = (typeof SUPPORTED_LOCALES)[number]["code"];
export const DEFAULT_LOCALE: Locale = "es";
// Cookie legible desde el navegador (no httpOnly): la cambia el selector de idioma.
export const LOCALE_COOKIE = "smb_locale";

export function isLocale(value: unknown): value is Locale {
  return typeof value === "string" && SUPPORTED_LOCALES.some((l) => l.code === value);
}

export const localeInfo = (code: Locale) => SUPPORTED_LOCALES.find((l) => l.code === code) ?? SUPPORTED_LOCALES[0];

// "en-US,en;q=0.9,es;q=0.8" → el primer idioma soportado por orden de preferencia (o null).
export function fromAcceptLanguage(header: string | null | undefined): Locale | null {
  if (!header) return null;
  const ranked = header
    .split(",")
    .map((part, i) => {
      const [tag, ...params] = part.trim().split(";");
      const q = params.map((p) => p.trim()).find((p) => p.startsWith("q="));
      return { base: tag.trim().toLowerCase().split("-")[0], q: q ? Number(q.slice(2)) || 0 : 1, i };
    })
    .filter((x) => x.base && x.q > 0)
    .sort((a, b) => b.q - a.q || a.i - b.i);
  return ranked.map((x) => x.base).find(isLocale) ?? null;
}
