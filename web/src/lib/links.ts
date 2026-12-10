import type { Kind } from "@/lib/kinds";

export function loginHref(next: string) {
  return `/entrar?next=${encodeURIComponent(next)}`;
}

// Las URLs públicas nunca llevan ids de la base: el lugar va por su slug y la calificación por su public_id.
// `slug` puede faltar en respuestas de un API anterior; entonces cae al id (la página redirige al slug).
type CafeRef = { id: number | null; slug?: string | null };
export const cafeRef = (c: CafeRef) => c.slug || String(c.id);

export function cafeHref(c: CafeRef, query?: Record<string, string | undefined>) {
  const qs = new URLSearchParams(Object.entries(query ?? {}).filter((e): e is [string, string] => e[1] != null));
  const q = qs.toString();
  return `/cafeterias/${encodeURIComponent(cafeRef(c))}${q ? `?${q}` : ""}`;
}

// La calificación dentro de la página de su lugar (?checkin=<public_id>).
export function checkinHref(c: { id: number; public_id?: string | null; cafe: CafeRef }, extra?: Record<string, string>) {
  return cafeHref(c.cafe, { checkin: c.public_id || String(c.id), ...extra });
}

// Paso 2 del flujo de calificar para un lugar que ya existe en nuestra base.
export function rateHref(place: CafeRef & { name: string; kind: Kind; address?: string | null }) {
  const qs = new URLSearchParams({ name: place.name, lugar: cafeRef(place), kind: place.kind });
  if (place.address) qs.set("address", place.address);
  return `/calificar/estrellas?${qs}`;
}
