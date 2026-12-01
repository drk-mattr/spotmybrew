"use client";

import Link from "next/link";
import { useRouter } from "next/navigation";
import { useEffect, useRef, useState } from "react";
import { clientApi, getPosition } from "@/lib/client";
import { calificaciones, distance, rating } from "@/lib/format";
import type { Cafe, Place } from "@/lib/types";
import { Arrow, Close, Plus, Search } from "@/components/Icons";
import KindIcon from "@/components/KindIcon";
import { KIND, KINDS, kindOf, type Kind } from "@/lib/kinds";

type Pos = { lat: number; lng: number };

function rateHref(p: Place) {
  const qs = new URLSearchParams({ name: p.name, kind: kindOf(p.kind) });
  if (p.id) qs.set("cafe_id", String(p.id));
  else if (p.place_id) qs.set("place_id", p.place_id);
  if (p.address) qs.set("address", p.address);
  return `/calificar/estrellas?${qs}`;
}

// Badge chico con el tipo de lugar (café o cerveza).
function KindBadge({ kind }: { kind: Kind }) {
  return (
    <span className="kind-tag" style={{ ["--k" as string]: KIND[kind].color }}>
      <KindIcon kind={kind} size={12} width={2.4} />
      {KIND[kind].label}
    </span>
  );
}

// Mini mapa ilustrado: tú al centro y puntos de lugares alrededor.
function MiniMap() {
  return (
    <div className="minimap" role="img" aria-label="Mapa con tu ubicación y lugares cercanos">
      <svg viewBox="0 0 350 120" preserveAspectRatio="xMidYMid slice" aria-hidden="true">
        <path d="M0 40h350M0 92h350M70 0v120M190 0v120M290 0v120M0 120 140 0" stroke="#2C241E" strokeWidth="10" />
        <circle cx="175" cy="62" r="22" fill="#FF6A2B" fillOpacity="0.18" />
        <circle cx="175" cy="62" r="8" fill="#FF6A2B" stroke="#120E0B" strokeWidth="3" />
        <circle cx="205" cy="48" r="6" fill="#FFC53D" />
        <circle cx="118" cy="86" r="6" fill="#F6EBDD" />
        <circle cx="262" cy="30" r="6" fill="#F6EBDD" />
        <circle cx="60" cy="24" r="6" fill="#F6EBDD" />
      </svg>
    </div>
  );
}

function Nearest({ p }: { p: Place }) {
  const d = distance(p.distance_m);
  return (
    <Link href={rateHref(p)} className="nearest">
      <div className="row-main" style={{ gap: 4 }}>
        <span className="nearest-tag">MÁS CERCANA{d && ` · ${d.toUpperCase()}`}</span>
        <span className="nearest-name">{p.name}</span>
        <span className="nearest-kind">
          <KindIcon kind={kindOf(p.kind)} size={13} width={2.4} />
          {KIND[kindOf(p.kind)].label}
        </span>
        <span className="nearest-sub">
          {p.checkins_count > 0 ? `★ ${rating(p.rating_avg)} · ${calificaciones(p.checkins_count)}` : "Sé el primero"}
        </span>
      </div>
      <span className="nearest-go">
        <Arrow />
      </span>
    </Link>
  );
}

function PlaceRow({ p }: { p: Place }) {
  const rated = p.checkins_count > 0 && p.rating_avg != null;
  return (
    <Link href={rateHref(p)} className="row">
      <div className="row-main">
        <span className="row-name">{p.name}</span>
        <span className="row-sub">
          <KindBadge kind={kindOf(p.kind)} /> {[distance(p.distance_m), rated ? calificaciones(p.checkins_count) : "Sé el primero"].filter(Boolean).join(" · ")}
        </span>
      </div>
      {rated ? (
        <span className="row-rate" style={{ fontSize: 18 }}>
          {rating(p.rating_avg)}
        </span>
      ) : (
        <span className="new-badge">NUEVO</span>
      )}
    </Link>
  );
}

// Paso 1 de 2. `fixture` solo lo usa la ruta de desarrollo para renderizar sin ubicación ni API.
export default function Donde({ fixture }: { fixture?: { pos: Pos; places: Place[] } }) {
  const router = useRouter();
  const [pos, setPos] = useState<Pos | null>(fixture?.pos ?? null);
  const [places, setPlaces] = useState<Place[] | null>(fixture?.places ?? null);
  const [query, setQuery] = useState("");
  const [error, setError] = useState<string | null>(null);
  const [adding, setAdding] = useState(false);
  const [newName, setNewName] = useState("");
  const [newKind, setNewKind] = useState<Kind>("coffee");
  const timer = useRef<ReturnType<typeof setTimeout>>(undefined);

  useEffect(() => {
    if (fixture) return;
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
  }, [fixture]);

  function search(value: string) {
    setQuery(value);
    clearTimeout(timer.current);
    if (fixture) return;
    timer.current = setTimeout(async () => {
      const q = value.trim();
      try {
        if (q.length < 2) {
          if (pos) setPlaces((await clientApi<{ items: Place[] }>(`/places/nearby?lat=${pos.lat}&lng=${pos.lng}`)).items);
          return;
        }
        const qs = new URLSearchParams({ q, ...(pos ? { lat: String(pos.lat), lng: String(pos.lng) } : {}) });
        setPlaces((await clientApi<{ items: Place[] }>(`/places/search?${qs}`)).items);
      } catch (e) {
        setError(e instanceof Error ? e.message : "No se pudo buscar");
      }
    }, 300);
  }

  async function addCafe() {
    if (!pos) return setError("Necesitamos tu ubicación para agregar el lugar");
    try {
      const cafe = await clientApi<Cafe>("/cafes", {
        method: "POST",
        body: JSON.stringify({ cafe: { name: newName.trim(), lat: pos.lat, lng: pos.lng, kind: newKind } }),
      });
      router.push(rateHref({ ...cafe, distance_m: 0 }));
    } catch (e) {
      setError(e instanceof Error ? e.message : "No se pudo agregar");
    }
  }

  const searching = query.trim().length >= 2;
  const [first, ...rest] = places ?? [];
  const featured = !searching && pos && first ? first : null;

  return (
    <main className="flow">
      <div style={{ display: "flex", flexDirection: "column", gap: 16 }}>
        <div className="flow-head">
          <Link href="/inicio" aria-label="Cerrar" className="circle">
            <Close />
          </Link>
          <span className="eyebrow">PASO 1 DE 2</span>
          <span className="spacer" />
        </div>
        <h1 className="h1" style={{ fontSize: 40 }}>
          ¿Dónde estás?
        </h1>
        <label className="search">
          <Search />
          <input type="search" placeholder="Buscar café o cerveza" aria-label="Buscar café o cerveza" value={query} onChange={(e) => search(e.target.value)} />
        </label>
      </div>

      {!searching && <MiniMap />}

      <div style={{ paddingTop: 18, display: "flex", flexDirection: "column", gap: 10 }}>
        {error && <p className="error">{error}</p>}
        {places === null && <p className="muted" style={{ margin: 0 }}>Buscando lugares cerca…</p>}
        {featured && <Nearest p={featured} />}
        {(featured ? rest : (places ?? [])).map((p) => (
          <PlaceRow key={p.place_id ?? `cafe-${p.id}`} p={p} />
        ))}

        {adding ? (
          <form
            className="sheet-card"
            onSubmit={(e) => {
              e.preventDefault();
              addCafe();
            }}
          >
            <div className="field" role="group" aria-label="¿Qué es?">
              ¿Qué es?
              <div className="chips">
                {KINDS.map((k) => (
                  <button key={k} type="button" className="chip" aria-pressed={newKind === k} onClick={() => setNewKind(k)}>
                    {KIND[k].label}
                  </button>
                ))}
              </div>
            </div>
            <label className="field">
              Nombre del lugar
              <input className="input" style={{ background: "var(--bg)" }} autoFocus value={newName} onChange={(e) => setNewName(e.target.value)} maxLength={120} />
            </label>
            <span className="muted" style={{ fontSize: 13 }}>
              La guardamos en tu ubicación actual.
            </span>
            <button className="btn" disabled={newName.trim().length < 2}>
              Agregar y calificar
            </button>
          </form>
        ) : (
          <button type="button" className="add-btn" onClick={() => setAdding(true)}>
            <Plus />
            ¿No está? Agrégala
          </button>
        )}
      </div>
    </main>
  );
}
