"use client";

import Link from "next/link";
import { useRouter } from "next/navigation";
import { useEffect, useRef, useState } from "react";
import { clientApi, getPosition } from "@/lib/client";
import { distance, rating } from "@/lib/format";
import type { Cafe, Place } from "@/lib/types";

function rateHref(p: Place) {
  const qs = new URLSearchParams({ name: p.name });
  if (p.id) qs.set("cafe_id", String(p.id));
  else if (p.place_id) qs.set("place_id", p.place_id);
  if (p.address) qs.set("address", p.address);
  return `/calificar/estrellas?${qs}`;
}

export default function DondePage() {
  const router = useRouter();
  const [pos, setPos] = useState<{ lat: number; lng: number } | null>(null);
  const [places, setPlaces] = useState<Place[] | null>(null);
  const [query, setQuery] = useState("");
  const [error, setError] = useState<string | null>(null);
  const [adding, setAdding] = useState(false);
  const [newName, setNewName] = useState("");
  const timer = useRef<ReturnType<typeof setTimeout>>(undefined);

  useEffect(() => {
    getPosition()
      .then(async (p) => {
        setPos(p);
        const res = await clientApi<{ items: Place[] }>(`/places/nearby?lat=${p.lat}&lng=${p.lng}`);
        setPlaces(res.items);
      })
      .catch((e) => {
        setError(e.message);
        setPlaces([]);
      });
  }, []);

  function search(value: string) {
    setQuery(value);
    clearTimeout(timer.current);
    timer.current = setTimeout(async () => {
      const q = value.trim();
      if (q.length < 2) {
        if (pos) setPlaces((await clientApi<{ items: Place[] }>(`/places/nearby?lat=${pos.lat}&lng=${pos.lng}`)).items);
        return;
      }
      const qs = new URLSearchParams({ q, ...(pos ? { lat: String(pos.lat), lng: String(pos.lng) } : {}) });
      try {
        setPlaces((await clientApi<{ items: Place[] }>(`/places/search?${qs}`)).items);
      } catch (e) {
        setError(e instanceof Error ? e.message : "No se pudo buscar");
      }
    }, 300);
  }

  async function addCafe() {
    if (!pos) return setError("Necesitamos tu ubicación para agregar la cafetería");
    try {
      const cafe = await clientApi<Cafe>("/cafes", {
        method: "POST",
        body: JSON.stringify({ cafe: { name: newName.trim(), lat: pos.lat, lng: pos.lng } }),
      });
      router.push(rateHref({ ...cafe, distance_m: 0 }));
    } catch (e) {
      setError(e instanceof Error ? e.message : "No se pudo agregar");
    }
  }

  return (
    <main className="page flow">
      <Link href="/inicio" className="link-btn">
        Cancelar
      </Link>
      <h1 className="title">¿Dónde estás?</h1>
      <input className="input" type="search" placeholder="Buscar cafetería" aria-label="Buscar cafetería" value={query} onChange={(e) => search(e.target.value)} />
      <span className="label">{query.trim().length >= 2 ? "Resultados" : "Cerca de ti"}</span>
      {error && <p className="error">{error}</p>}

      {places === null && <p className="muted">Buscando cafeterías cerca…</p>}
      <div style={{ display: "flex", flexDirection: "column", gap: 8 }}>
        {places?.map((p, i) => (
          <Link key={p.place_id ?? `cafe-${p.id}`} href={rateHref(p)} className={i === 0 && !query ? "row featured" : "row"}>
            <div className="row-main">
              {i === 0 && !query && <span className="badge">MÁS CERCANA</span>}
              <span className="row-name">{p.name}</span>
              <span className="muted small">
                {[distance(p.distance_m), p.checkins_count > 0 ? `★ ${rating(p.rating_avg)} · ${p.checkins_count} calificaciones` : "Sin calificaciones aún"]
                  .filter(Boolean)
                  .join(" · ")}
              </span>
            </div>
            <span aria-hidden="true">›</span>
          </Link>
        ))}
      </div>

      {adding ? (
        <form
          className="card"
          onSubmit={(e) => {
            e.preventDefault();
            addCafe();
          }}
        >
          <label className="field">
            Nombre de la cafetería
            <input className="input" autoFocus value={newName} onChange={(e) => setNewName(e.target.value)} maxLength={120} />
          </label>
          <span className="muted small">La guardamos en tu ubicación actual.</span>
          <button className="btn" disabled={newName.trim().length < 2}>
            Agregar y calificar
          </button>
        </form>
      ) : (
        <button className="btn secondary" style={{ borderStyle: "dashed" }} onClick={() => setAdding(true)}>
          ¿No está? Agrégala
        </button>
      )}
    </main>
  );
}
