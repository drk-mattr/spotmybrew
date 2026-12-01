"use client";

import Link from "next/link";
import { useEffect, useState } from "react";
import { clientApi, getPosition } from "@/lib/client";
import { calificaciones, distance, metersBetween, rating } from "@/lib/format";
import type { MapCafe, Place } from "@/lib/types";
import type { Kind } from "@/lib/kinds";
import { loginHref } from "@/lib/links";

// Con sesión: Google + nuestra base (/places/nearby). Sin sesión: solo lugares ya calificados
// (/cafes/map, público y sin costo de Google), ordenados por distancia en el navegador.
async function anonymousNearby(pos: { lat: number; lng: number }, kind: Kind): Promise<Place[]> {
  const { items } = await clientApi<{ items: MapCafe[] }>(`/cafes/map?kind=${kind}`);
  return items
    .map((c) => ({ id: c.id, kind: c.kind, place_id: null, name: c.name, address: c.address, lat: c.lat, lng: c.lng, rating_avg: c.rating_avg, checkins_count: c.checkins_count, distance_m: metersBetween(pos, c) }))
    .sort((a, b) => a.distance_m - b.distance_m)
    .slice(0, 30);
}

export default function Cerca({ kind, loggedIn }: { kind: Kind; loggedIn: boolean }) {
  const [places, setPlaces] = useState<Place[] | null>(null);
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    getPosition()
      .then((p) => (loggedIn ? clientApi<{ items: Place[] }>(`/places/nearby?lat=${p.lat}&lng=${p.lng}&kind=${kind}`).then((r) => r.items) : anonymousNearby(p, kind)))
      .then(setPlaces)
      .catch((e) => setError(e.message));
  }, [kind, loggedIn]);

  if (error) return <p className="error">{error}</p>;
  if (!places) return <p className="muted">Buscando lugares cerca…</p>;
  if (places.length === 0) return <p className="empty">No encontramos lugares cerca.</p>;

  return (
    <>
      {places.map((p) => {
        const qs = new URLSearchParams({ name: p.name, kind: p.kind, ...(p.place_id ? { place_id: p.place_id } : {}), ...(p.address ? { address: p.address } : {}) });
        const rate = `/calificar/estrellas?${qs}`;
        const href = p.id ? `/cafeterias/${p.id}` : loggedIn ? rate : loginHref(rate);
        const rated = p.checkins_count > 0 && p.rating_avg != null;
        return (
          <Link key={p.place_id ?? `cafe-${p.id}`} href={href} className="row">
            <div className="row-main">
              <span className="row-name">{p.name}</span>
              <span className="row-sub">{[distance(p.distance_m), rated ? calificaciones(p.checkins_count) : "Sé el primero"].filter(Boolean).join(" · ")}</span>
            </div>
            {rated ? <span className="row-rate">{rating(p.rating_avg)}</span> : <span className="new-badge">NUEVO</span>}
          </Link>
        );
      })}
    </>
  );
}
