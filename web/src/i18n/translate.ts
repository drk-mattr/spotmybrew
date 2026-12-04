import type es from "@/messages/es.json";
import { localeInfo, type Locale } from "./locales";

// es.json es la fuente: sus llaves definen qué se puede traducir (los demás idiomas siguen su forma).
export type Messages = typeof es;

// Una llave es una hoja: texto, lista de textos o plural ({ "one": "…", "other": "…" }).
type Leaf = string | readonly string[] | { other: string };
type Keys<T, P extends string = ""> = {
  [K in keyof T & string]: T[K] extends Leaf ? `${P}${K}` : Keys<T[K], `${P}${K}.`>;
}[keyof T & string];
export type MessageKey = Keys<Messages>;

export type Vars = Record<string, string | number | null | undefined>;

export type T = {
  (key: MessageKey, vars?: Vars): string;
  // Listas y objetos tal cual (p. ej. los puntos de "Bloquear").
  raw: <V = unknown>(key: MessageKey) => V;
  locale: Locale;
  // Etiqueta para Intl (es-MX, en-US): fechas y números.
  intl: string;
  // Número con separadores del idioma.
  n: (value: number, opts?: Intl.NumberFormatOptions) => string;
  // Fecha con Intl.DateTimeFormat del idioma.
  date: (iso: string | number | Date, opts?: Intl.DateTimeFormatOptions) => string;
};

function lookup(dict: unknown, key: string): unknown {
  let node = dict;
  for (const part of key.split(".")) {
    if (node == null || typeof node !== "object") return undefined;
    node = (node as Record<string, unknown>)[part];
  }
  return node;
}

// Copia profunda de `base` con lo que traiga `over` encima: lo que falte en inglés sale en español, nunca la llave.
export function mergeMessages<M>(base: M, over: unknown): M {
  if (over == null || typeof over !== "object" || Array.isArray(over) || base == null || typeof base !== "object" || Array.isArray(base)) {
    return (over ?? base) as M;
  }
  const out: Record<string, unknown> = { ...(base as Record<string, unknown>) };
  for (const [k, v] of Object.entries(over as Record<string, unknown>)) out[k] = mergeMessages(out[k], v);
  return out as M;
}

export function createT(locale: Locale, messages: Messages): T {
  const intl = localeInfo(locale).intl;
  const plural = new Intl.PluralRules(intl);
  const num = (value: number, opts?: Intl.NumberFormatOptions) => new Intl.NumberFormat(intl, opts).format(value);

  const t = ((key: string, vars?: Vars) => {
    let value = lookup(messages, key);
    if (value && typeof value === "object" && !Array.isArray(value) && "other" in value) {
      const count = Number(vars?.count ?? 0);
      const forms = value as Record<string, string>;
      value = (count === 0 && forms.zero) || forms[plural.select(count)] || forms.other;
    }
    if (typeof value !== "string") return key;
    if (!vars) return value;
    return value.replace(/\{(\w+)\}/g, (match, name: string) => {
      const v = vars[name];
      if (v == null) return "";
      return typeof v === "number" ? num(v) : v;
    });
  }) as T;

  t.raw = <V,>(key: MessageKey) => lookup(messages, key) as V;
  t.locale = locale;
  t.intl = intl;
  t.n = num;
  t.date = (iso, opts) => new Date(iso).toLocaleDateString(intl, opts);
  return t;
}
