import es from "@/messages/es.json";
import en from "@/messages/en.json";
import { DEFAULT_LOCALE, type Locale } from "./locales";
import { mergeMessages, type Messages } from "./translate";

// Diccionarios por idioma. Lo que falte en uno sale del idioma por defecto (es).
const DICTS: Record<Locale, unknown> = { es, en };

const cache = new Map<Locale, Messages>();
export function getMessages(locale: Locale): Messages {
  let m = cache.get(locale);
  if (!m) {
    m = locale === DEFAULT_LOCALE ? (es as Messages) : mergeMessages(es as Messages, DICTS[locale]);
    cache.set(locale, m);
  }
  return m;
}
