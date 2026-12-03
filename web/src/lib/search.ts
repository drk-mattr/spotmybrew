"use client";

import { useEffect, useMemo, useState } from "react";
import { clientApi } from "@/lib/client";
import type { Cafe, User } from "@/lib/types";
import { isGoogle, ourPlaces, type PlaceHit } from "@/lib/places";

export { isGoogle, mergeById, ourPlaces, type PlaceHit } from "@/lib/places";
import type { Kind } from "@/lib/kinds";

type Pos = { lat: number; lng: number } | null;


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

// GET /v1/places/search (q ≥ 2): los nuestros que coinciden por nombre en CUALQUIER ciudad (por distancia si hay
// ubicación) y, con q ≥ 3, los de Google que aún no tenemos. La búsqueda es global; solo el radio del mapa la acota.
export function usePlaceSearch(query: string, { pos = null, kind = null }: { pos?: Pos; kind?: Kind | null } = {}) {
  const q = query.trim();
  const lat = pos ? pos.lat.toFixed(3) : "";
  const lng = pos ? pos.lng.toFixed(3) : "";
  const { data, loading } = useDebounced<PlaceHit[]>(
    q.length >= 2
      ? () => {
          const qs = new URLSearchParams({ q, ...(lat ? { lat, lng } : {}), ...(kind ? { kind } : {}) });
          return clientApi<{ items: PlaceHit[] }>(`/places/search?${qs}`).then((r) => r.items);
        }
      : null,
    [q, lat, lng, kind],
    300,
  );
  const wantsGoogle = q.length >= 3;
  return useMemo(
    () => ({
      // LUGARES: se mezclan con los que ya tengas en pantalla (sin repetir id).
      ours: ourPlaces(data ?? []),
      // EN GOOGLE MAPS: null mientras no aplica (q < 3) o no ha llegado.
      google: wantsGoogle && data ? data.filter(isGoogle) : null,
      loading,
    }),
    [data, loading, wantsGoogle],
  );
}

// EN GOOGLE MAPS solamente (para quien no necesita los nuestros).
export function useGoogleSearch(query: string, opts: { pos?: Pos; kind?: Kind | null } = {}) {
  const { google, loading } = usePlaceSearch(query, opts);
  return { data: google, loading };
}



// Agrega un lugar de Google a SpotMyBrew (o regresa el que ya existe). Pide sesión.
export function addFromPlace(placeId: string) {
  return clientApi<Cafe>("/cafes/from_place", { method: "POST", body: JSON.stringify({ place_id: placeId }) });
}
