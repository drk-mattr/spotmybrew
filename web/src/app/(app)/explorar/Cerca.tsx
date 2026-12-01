"use client";

import Link from "next/link";
import { useEffect, useState } from "react";
import { clientApi, getPosition } from "@/lib/client";
import { calificaciones, distance, rating } from "@/lib/format";
import type { Place } from "@/lib/types";

export default function Cerca() {
  const [places, setPlaces] = useState<Place[] | null>(null);
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    getPosition()
      .then((p) => clientApi<{ items: Place[] }>(`/places/nearby?lat=${p.lat}&lng=${p.lng}`))
      .then((res) => setPlaces(res.items))
      .catch((e) => setError(e.message));
  }, []);

  if (error) return <p className="error">{error}</p>;
  if (!places) return <p className="muted">Buscando cafeterías cerca…</p>;
  if (places.length === 0) return <p className="empty">No encontramos cafeterías cerca.</p>;

  return (
    <>
      {places.map((p) => {
        const qs = new URLSearchParams({ name: p.name, ...(p.place_id ? { place_id: p.place_id } : {}), ...(p.address ? { address: p.address } : {}) });
        const href = p.id ? `/cafeterias/${p.id}` : `/calificar/estrellas?${qs}`;
        const rated = p.checkins_count > 0 && p.rating_avg != null;
        return (
          <Link key={p.place_id ?? `cafe-${p.id}`} href={href} className="row">
            <div className="row-main">
              <span className="row-name">{p.name}</span>
              <span className="row-sub">{[distance(p.distance_m), rated ? calificaciones(p.checkins_count) : "Sé el primero"].filter(Boolean).join(" · ")}</span>
            </div>
            {rated ? <span className="row-rate">{rating(p.rating_avg)}</span> : <span className="new-badge">NUEVA</span>}
          </Link>
        );
      })}
    </>
  );
}
