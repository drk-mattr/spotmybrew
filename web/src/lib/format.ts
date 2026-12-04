import type { T } from "@/i18n/translate";

// "hace 5 min", "ayer", "3 days ago"… con Intl.RelativeTimeFormat en el idioma de `t`.
export function timeAgo(iso: string, t: T) {
  const seconds = Math.max(0, (Date.now() - new Date(iso).getTime()) / 1000);
  if (seconds < 60) return t("time.justNow");
  const rtf = new Intl.RelativeTimeFormat(t.intl, { numeric: "auto", style: "short" });
  const minutes = Math.floor(seconds / 60);
  if (minutes < 60) return rtf.format(-minutes, "minute");
  const hours = Math.floor(minutes / 60);
  if (hours < 24) return rtf.format(-hours, "hour");
  const days = Math.floor(hours / 24);
  if (days < 7) return rtf.format(-days, "day");
  return t.date(iso, { day: "numeric", month: "short" });
}

// "Hoy", "Ayer", "Hace 3 días" para el historial del perfil.
export function dayLabel(iso: string, t: T, now = new Date()) {
  const start = (d: Date) => new Date(d.getFullYear(), d.getMonth(), d.getDate()).getTime();
  const days = Math.round((start(now) - start(new Date(iso))) / 86_400_000);
  if (days <= 0) return t("time.today");
  if (days === 1) return t("time.yesterday");
  if (days < 7) {
    const s = new Intl.RelativeTimeFormat(t.intl, { numeric: "auto" }).format(-days, "day");
    return s.charAt(0).toUpperCase() + s.slice(1);
  }
  return t.date(iso, { day: "numeric", month: "short" });
}

// Fecha y hora completas (paneles de admin).
export const dateTime = (iso: string | null | undefined, t: T) =>
  iso ? new Date(iso).toLocaleString(t.intl, { day: "numeric", month: "short", year: "numeric", hour: "numeric", minute: "2-digit" }) : "";

export function distance(m: number | null | undefined) {
  if (m == null) return "";
  return m < 1000 ? `${Math.round(m)} m` : `${(m / 1000).toFixed(1)} km`;
}

export function rating(n: number | null | undefined) {
  return n == null ? "—" : n.toFixed(1);
}

export const calificaciones = (n: number, t: T) => t("common.ratings", { count: n });

// Palabra para la calificación: piso, mínimo 1. 4.5 → "Muy bueno".
export function ratingWord(n: number, t: T) {
  return t.raw<string[]>("rating.words")[Math.min(5, Math.max(1, Math.floor(n))) - 1];
}

export function initials(user: { username: string | null; display_name: string | null }) {
  const source = user.display_name || user.username || "?";
  return source.slice(0, 2).toUpperCase();
}

export function initial(user: { username: string | null; display_name: string | null }) {
  return (user.display_name || user.username || "?").slice(0, 1).toUpperCase();
}

// Distancia en metros entre dos puntos (haversine).
export function metersBetween(a: { lat: number; lng: number }, b: { lat: number; lng: number }) {
  const r = 6_371_000;
  const rad = (d: number) => (d * Math.PI) / 180;
  const dLat = rad(b.lat - a.lat);
  const dLng = rad(b.lng - a.lng);
  const h = Math.sin(dLat / 2) ** 2 + Math.cos(rad(a.lat)) * Math.cos(rad(b.lat)) * Math.sin(dLng / 2) ** 2;
  return Math.round(2 * r * Math.asin(Math.sqrt(h)));
}
