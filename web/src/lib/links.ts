import type { Kind } from "@/lib/kinds";

export function loginHref(next: string) {
  return `/entrar?next=${encodeURIComponent(next)}`;
}

// Paso 2 del flujo de calificar para un lugar que ya existe en nuestra base.
export function rateHref(place: { id: number; name: string; kind: Kind; address?: string | null }) {
  const qs = new URLSearchParams({ name: place.name, cafe_id: String(place.id), kind: place.kind });
  if (place.address) qs.set("address", place.address);
  return `/calificar/estrellas?${qs}`;
}
