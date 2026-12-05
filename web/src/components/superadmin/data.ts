// Utilidades del superadmin (servidor y cliente): el API puede mandar formas distintas, aquí se normalizan.
import type { MessageKey, T } from "@/i18n/translate";
import type { SuperTable } from "@/lib/types";

export const TABLES: SuperTable[] = [
  "users", "checkins", "comments", "reposts", "likes", "follows", "cafes", "drinks",
  "claims", "reports", "admin_actions", "devices", "push_deliveries", "notifications", "sessions",
  // Contrato v7: solo metadatos (nunca el contenido de mensajes ni la media de stories ajenas).
  "conversations", "stories",
];
export const isTable = (v: unknown): v is SuperTable => typeof v === "string" && (TABLES as string[]).includes(v);

// Órdenes que ofrecemos por tabla (se mandan tal cual en ?sort=; si el API no los conoce, los ignora).
export const SORTS: Partial<Record<SuperTable, string[]>> = {
  users: ["newest", "oldest", "last_seen", "checkins"],
  cafes: ["newest", "oldest", "checkins", "rating"],
  drinks: ["newest", "oldest", "checkins", "rating"],
  checkins: ["newest", "oldest", "likes", "comments"],
};
export const sortsFor = (table: SuperTable) => SORTS[table] ?? ["newest", "oldest"];

const isObj = (v: unknown): v is Record<string, unknown> => v != null && typeof v === "object" && !Array.isArray(v);

// { user: { username: "ana" } } → { "user.username": "ana" }. Listas se quedan como valor (se cuentan al pintar).
export function flatten(row: Record<string, unknown>, prefix = "", out: Record<string, unknown> = {}, depth = 0) {
  for (const [k, v] of Object.entries(row)) {
    const key = prefix + k;
    if (isObj(v) && depth < 2) flatten(v, `${key}.`, out, depth + 1);
    else out[key] = v;
  }
  return out;
}

// Etiqueta traducida si existe en superadmin.<group>.<key>; si no, la llave legible ("active_7d" → "active 7d").
export function label(t: T, group: "totals" | "series" | "tops" | "tables" | "columns" | "sorts", key: string) {
  const dict = t.raw<Record<string, string> | undefined>(`superadmin.${group}` as MessageKey);
  const k = key.replace(/\./g, "_");
  return (dict && typeof dict[k] === "string" && dict[k]) || (group === "columns" ? key : key.replace(/[._]/g, " "));
}

const SERIES_KEYS = ["signups", "checkins", "comments", "reposts", "likes", "places_added", "active_users", "messages", "conversations", "groups", "stories", "story_views"];

// Totales: números sueltos (en `totals` o en la raíz), aplanando objetos (devices.ios, push.sent_24h…).
export function normalizeTotals(data: Record<string, unknown> | null): [string, number][] {
  if (!data) return [];
  const src = isObj(data.totals)
    ? data.totals
    : Object.fromEntries(Object.entries(data).filter(([k]) => !["series", "daily", "tops", "days"].includes(k) && !k.startsWith("top_") && !SERIES_KEYS.includes(k)));
  const flat = flatten(src as Record<string, unknown>);
  return Object.entries(flat).filter((e): e is [string, number] => typeof e[1] === "number" && Number.isFinite(e[1]));
}

export type Point = { date: string; value: number };
const num = (v: unknown) => (typeof v === "number" ? v : typeof v === "string" && v.trim() !== "" && !isNaN(Number(v)) ? Number(v) : null);

// Una serie: [{ date, count|value }] , [[date, n]] o { "2026-12-01": n }.
export function normalizeSeries(raw: unknown): Point[] {
  let pts: Point[] = [];
  if (Array.isArray(raw)) {
    pts = raw.flatMap((p) => {
      if (Array.isArray(p) && p.length >= 2 && num(p[1]) != null) return [{ date: String(p[0]), value: num(p[1])! }];
      if (isObj(p)) {
        const date = p.date ?? p.day ?? p.d;
        const value = num(p.count ?? p.value ?? p.n ?? p.total);
        if (date != null && value != null) return [{ date: String(date), value }];
      }
      return [];
    });
  } else if (isObj(raw)) {
    pts = Object.entries(raw).flatMap(([date, v]) => (num(v) != null ? [{ date, value: num(v)! }] : []));
  }
  return pts.sort((a, b) => a.date.localeCompare(b.date));
}

// Series: en `series`/`daily` como objeto { nombre: serie } o como lista [{ date, signups, checkins… }].
export function normalizeAllSeries(data: Record<string, unknown> | null): [string, Point[]][] {
  if (!data) return [];
  const src = data.series ?? data.daily;
  const out = new Map<string, Point[]>();
  if (isObj(src)) {
    for (const [name, raw] of Object.entries(src)) {
      const pts = normalizeSeries(raw);
      if (pts.length) out.set(name, pts);
    }
  } else if (Array.isArray(src)) {
    for (const row of src) {
      if (!isObj(row)) continue;
      const date = row.date ?? row.day;
      if (date == null) continue;
      for (const [k, v] of Object.entries(row)) {
        if (k === "date" || k === "day" || num(v) == null) continue;
        out.set(k, [...(out.get(k) ?? []), { date: String(date), value: num(v)! }]);
      }
    }
  }
  // Series sueltas en la raíz (signups: [...]).
  for (const k of SERIES_KEYS) if (!out.has(k) && data[k] != null && typeof data[k] !== "number") {
    const pts = normalizeSeries(data[k]);
    if (pts.length) out.set(k, pts);
  }
  const order = (k: string) => (SERIES_KEYS.indexOf(k) + 1 || 99);
  return [...out.entries()].map(([k, v]) => [k, v.sort((a, b) => a.date.localeCompare(b.date))] as [string, Point[]]).sort((a, b) => order(a[0]) - order(b[0]));
}

export type TopItem = { name: string; value: number | null; href?: string };

function topItem(x: unknown): TopItem | null {
  if (!isObj(x)) return null;
  const cafe = isObj(x.cafe) ? x.cafe : null;
  const user = isObj(x.user) ? x.user : null;
  const username = (x.username ?? user?.username) as string | undefined;
  const name = x.name ?? x.city_name ?? x.city ?? x.country_name ?? x.country ?? x.country_code ?? cafe?.name ?? (username ? `@${username}` : null) ?? x.label;
  if (name == null) return null;
  const value = num(x.checkins_count ?? x.checkins ?? x.count ?? x.value ?? x.total);
  const cafeId = cafe?.id ?? (x.cafe_id as unknown);
  const userId = x.user_id ?? user?.id ?? (username ? x.id : undefined);
  const href = userId != null ? `/superadmin/usuarios/${userId}` : cafeId != null ? `/cafeterias/${cafeId}` : x.kind && x.id != null ? `/cafeterias/${x.id}` : undefined;
  return { name: String(name), value, href };
}

// Tops: top_cities / top_countries / top_places|top_cafes / top_users, o dentro de `tops`.
export function normalizeTops(data: Record<string, unknown> | null): [string, TopItem[]][] {
  if (!data) return [];
  const found = new Map<string, unknown>();
  if (isObj(data.tops)) for (const [k, v] of Object.entries(data.tops)) found.set(k, v);
  for (const [k, v] of Object.entries(data)) if (k.startsWith("top_")) found.set(k.slice(4), v);
  const alias: Record<string, string> = { cafes: "places" };
  return [...found.entries()]
    .map(([k, v]) => [alias[k] ?? k, Array.isArray(v) ? (v.map(topItem).filter(Boolean) as TopItem[]) : []] as [string, TopItem[]])
    .filter(([, items]) => items.length);
}

const ISO = /^\d{4}-\d{2}-\d{2}(T[\d:.]+(Z|[+-]\d{2}:?\d{2})?)?$/;
export const isDateValue = (key: string, v: unknown) => typeof v === "string" && (key.endsWith("_at") || key.endsWith("last_seen") || ISO.test(v)) && !isNaN(Date.parse(v));

// Texto de una celda: fechas en el idioma, booleanos ✓/—, listas con su tamaño.
export function cellText(t: T, key: string, v: unknown): string {
  if (v == null || v === "") return "—";
  if (typeof v === "boolean") return v ? "✓" : "—";
  if (typeof v === "number") return t.n(v);
  if (isDateValue(key, v)) return new Date(v as string).toLocaleString(t.intl, { day: "numeric", month: "short", year: "2-digit", hour: "numeric", minute: "2-digit" });
  if (Array.isArray(v)) return v.length && v.every((x) => typeof x !== "object") ? v.join(", ") : t("superadmin.listCount", { count: v.length });
  if (typeof v === "object") return JSON.stringify(v);
  return String(v);
}

// Columnas: unión de llaves de las filas aplanadas, con id primero.
export function columnsOf(rows: Record<string, unknown>[]) {
  const set = new Set<string>();
  for (const r of rows) for (const k of Object.keys(r)) set.add(k);
  const cols = [...set];
  return cols.sort((a, b) => (a === "id" ? -1 : b === "id" ? 1 : 0));
}
