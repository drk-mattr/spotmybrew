import type { MapCafe, Place } from "@/lib/types";

// Ayudas de /v1/places/search sin "use client": las usan /buscar (servidor) y las búsquedas del navegador.

// Resultado de /v1/places/search: los nuestros (source_item "spotmybrew") y los de Google que aún no tenemos.
export type PlaceHit = Place & { source_item?: "spotmybrew" | "google" };

export const isGoogle = (p: PlaceHit) => p.source_item === "google" || (p.source_item == null && p.id == null && Boolean(p.place_id));

// Los nuestros traen lo mismo que /v1/cafes/map (id, rank, foto…).
export const ourPlaces = (items: PlaceHit[]) => items.filter((p) => !isGoogle(p) && p.id != null) as unknown as MapCafe[];

// Junta dos listas de lugares sin repetir id (la primera manda).
export function mergeById<T extends { id: number }>(first: T[], extra: T[]): T[] {
  const seen = new Set(first.map((c) => c.id));
  return [...first, ...extra.filter((c) => !seen.has(c.id) && (seen.add(c.id), true))];
}
