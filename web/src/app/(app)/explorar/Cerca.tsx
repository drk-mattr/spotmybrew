"use client";

import Link from "next/link";
import { useEffect, useState } from "react";
import { clientApi, getPosition } from "@/lib/client";
import { calificaciones, distance, rating } from "@/lib/format";
import type { Place } from "@/lib/types";
import type { Kind } from "@/lib/kinds";

export default function Cerca({ kind }: { kind: Kind }) {
  const [places, setPlaces] = useState<Place[] | null>(null);
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    getPosition()
      .then((p) => clientApi<{ items: Place[] }>(`/places/nearby?lat=${p.lat}&lng=${p.lng}&kind=${kind}`))
      .then((res) => setPlaces(res.items))
      .catch((e) => setError(e.message));
  }, [kind]);

  if (error) return <p className="error">{error}</p>;
  if (!places) return <p className="muted">Buscando lugares cerca…</p>;
  if (places.length === 0) return <p className="empty">No encontramos lugares cerca.</p>;

  return (
    <>
      {places.map((p) => {
        const qs = new URLSearchParams({ name: p.name, kind: p.kind, ...(p.place_id ? { place_id: p.place_id } : {}), ...(p.address ? { address: p.address } : {}) });
        const href = p.id ? `/cafeterias/${p.id}` : `/calificar/estrellas?${qs}`;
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
