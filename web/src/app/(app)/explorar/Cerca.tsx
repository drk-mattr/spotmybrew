"use client";

import Link from "next/link";
import { useEffect, useState } from "react";
import { clientApi, getPosition } from "@/lib/client";
import { distance, rating } from "@/lib/format";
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

  return (
    <>
      {places.map((p) => {
        const qs = new URLSearchParams({ name: p.name, ...(p.place_id ? { place_id: p.place_id } : {}), ...(p.address ? { address: p.address } : {}) });
        const href = p.id ? `/cafeterias/${p.id}` : `/calificar/estrellas?${qs}`;
        return (
          <Link key={p.place_id ?? `cafe-${p.id}`} href={href} className="row">
            <div className="row-main">
              <span className="row-name">{p.name}</span>
              <span className="muted small">
                {distance(p.distance_m)} · {p.checkins_count > 0 ? `${p.checkins_count} calificaciones` : "Sé el primero en calificarla"}
              </span>
            </div>
            {p.rating_avg != null && (
              <strong>
                <span style={{ color: "var(--star)" }}>★</span> {rating(p.rating_avg)}
              </strong>
            )}
          </Link>
        );
      })}
    </>
  );
}
