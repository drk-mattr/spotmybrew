"use client";

import { useEffect, useState } from "react";
import { clientApi } from "@/lib/client";
import type { Cafe, Place, User } from "@/lib/types";
import type { Kind } from "@/lib/kinds";

type Pos = { lat: number; lng: number } | null;

// Resultado de /v1/places/search: los nuestros (source_item "spotmybrew") y los de Google que aún no tenemos.
export type PlaceHit = Place & { source_item?: "spotmybrew" | "google" };

// Búsquedas que se disparan mientras escribes, con espera corta. Cada una regresa null mientras no aplica.
function useDebounced<T>(run: (() => Promise<T>) | null, deps: unknown[], wait: number) {
  const [state, setState] = useState<{ data: T | null; loading: boolean }>({ data: null, loading: false });
  useEffect(() => {
    let alive = true;
    if (!run) {
      const t = setTimeout(() => alive && setState({ data: null, loading: false }), 0);
      return () => {
        alive = false;
        clearTimeout(t);
      };
    }
    const t = setTimeout(async () => {
      setState((s) => ({ ...s, loading: true }));
      try {
        const data = await run();
        if (alive) setState({ data, loading: false });
      } catch {
        if (alive) setState({ data: null, loading: false });
      }
    }, wait);
    return () => {
      alive = false;
      clearTimeout(t);
    };
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, deps);
  return state;
}

// PERSONAS: GET /v1/users/search (público).
export function usePeopleSearch(query: string, limit = 5) {
  const q = query.trim();
  return useDebounced<User[]>(q.length >= 2 ? () => clientApi<{ items: User[] }>(`/users/search?${new URLSearchParams({ q, limit: String(limit) })}`).then((r) => r.items) : null, [q, limit], 250);
}

// EN GOOGLE MAPS: GET /v1/places/search con q ≥ 3. Solo los de Google (los nuestros ya salen en LUGARES).
export function useGoogleSearch(query: string, { pos = null, kind = null }: { pos?: Pos; kind?: Kind | null } = {}) {
  const q = query.trim();
  const lat = pos ? pos.lat.toFixed(3) : "";
  const lng = pos ? pos.lng.toFixed(3) : "";
  return useDebounced<PlaceHit[]>(
    q.length >= 3
      ? () => {
          const qs = new URLSearchParams({ q, ...(lat ? { lat, lng } : {}), ...(kind ? { kind } : {}) });
          return clientApi<{ items: PlaceHit[] }>(`/places/search?${qs}`).then((r) => r.items.filter(isGoogle));
        }
      : null,
    [q, lat, lng, kind],
    300,
  );
}

export const isGoogle = (p: PlaceHit) => p.source_item === "google" || (p.source_item == null && p.id == null && Boolean(p.place_id));

// Agrega un lugar de Google a SpotMyBrew (o regresa el que ya existe). Pide sesión.
export function addFromPlace(placeId: string) {
  return clientApi<Cafe>("/cafes/from_place", { method: "POST", body: JSON.stringify({ place_id: placeId }) });
}
