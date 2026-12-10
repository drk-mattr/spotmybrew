"use client";

import Link from "next/link";
import { useEffect, useRef, useState } from "react";
import { clientApi, getPosition } from "@/lib/client";
import { calificaciones, distance, rating } from "@/lib/format";
import type { Place } from "@/lib/types";
import { Arrow, Close, Plus, Search } from "@/components/Icons";
import KindIcon from "@/components/KindIcon";
import AddPlace from "@/components/AddPlace";
import { KIND, kindLabel, kindOf, type Kind } from "@/lib/kinds";
import { FlowLink, useFlow, useFlowGo } from "@/components/Flow";
import { useT } from "@/i18n/client";
import { isGoogle, type PlaceHit } from "@/lib/search";

type Pos = { lat: number; lng: number };

function rateHref(p: Place) {
  const qs = new URLSearchParams({ name: p.name, kind: kindOf(p.kind) });
  if (p.id) qs.set("lugar", p.slug || String(p.id));
  else if (p.place_id) qs.set("place_id", p.place_id);
  if (p.address) qs.set("address", p.address);
  return `/calificar/estrellas?${qs}`;
}

// Badge chico con el tipo de lugar (café o cerveza).
function KindBadge({ kind }: { kind: Kind }) {
  const t = useT();
  return (
    <span className="kind-tag" style={{ ["--k" as string]: KIND[kind].color }}>
      <KindIcon kind={kind} size={12} width={2.4} />
      {kindLabel(t, kind)}
    </span>
  );
}

// Mini mapa ilustrado: tú al centro y puntos de lugares alrededor.
function MiniMap() {
  const t = useT();
  return (
    <div className="minimap" role="img" aria-label={t("rate.miniMap")}>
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
  const t = useT();
  const d = distance(p.distance_m);
  return (
    <FlowLink href={rateHref(p)} className="nearest">
      <div className="row-main" style={{ gap: 4 }}>
        <span className="nearest-tag">{t("rate.nearest")}{d && ` · ${d.toUpperCase()}`}</span>
        <span className="nearest-name">{p.name}</span>
        <span className="nearest-kind">
          <KindIcon kind={kindOf(p.kind)} size={13} width={2.4} />
          {kindLabel(t, kindOf(p.kind))}
        </span>
        <span className="nearest-sub">
          {p.checkins_count > 0 ? `★ ${rating(p.rating_avg)} · ${calificaciones(p.checkins_count, t)}` : t("rate.beFirst")}
        </span>
      </div>
      <span className="nearest-go">
        <Arrow />
      </span>
    </FlowLink>
  );
}

function PlaceRow({ p }: { p: Place }) {
  const t = useT();
  const rated = p.checkins_count > 0 && p.rating_avg != null;
  return (
    <FlowLink href={rateHref(p)} className="row">
      <div className="row-main">
        <span className="row-name">{p.name}</span>
        <span className="row-sub">
          <KindBadge kind={kindOf(p.kind)} /> {[distance(p.distance_m), rated ? calificaciones(p.checkins_count, t) : t("rate.beFirst")].filter(Boolean).join(" · ")}
        </span>
      </div>
      {rated ? (
        <span className="row-rate" style={{ fontSize: 18 }}>
          {rating(p.rating_avg)}
        </span>
      ) : (
        <span className="new-badge">{t("rate.newBadge")}</span>
      )}
    </FlowLink>
  );
}

// Paso 1 de 2. `fixture` solo lo usa la ruta de desarrollo para renderizar sin ubicación ni API.
export default function Donde({ fixture }: { fixture?: { pos: Pos; places: Place[] } }) {
  const flow = useFlow();
  const t = useT();
  const go = useFlowGo();
  const [pos, setPos] = useState<Pos | null>(fixture?.pos ?? null);
  const [places, setPlaces] = useState<Place[] | null>(fixture?.places ?? null);
  const [query, setQuery] = useState("");
  const [error, setError] = useState<string | null>(null);
  const [adding, setAdding] = useState(false);
  const timer = useRef<ReturnType<typeof setTimeout>>(undefined);

  useEffect(() => {
    if (fixture) return;
    getPosition(t)
      .then(async (p) => {
        setPos(p);
        const res = await clientApi<{ items: Place[] }>(`/places/nearby?lat=${p.lat}&lng=${p.lng}`);
        setPlaces(res.items);
      })
      .catch((e) => {
        setError(e.message);
        setPlaces([]);
      });
  }, [fixture, t]);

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
        setError(e instanceof Error ? e.message : t("rate.searchFailed"));
      }
    }, 300);
  }

  const searching = query.trim().length >= 2;
  const [first, ...rest] = places ?? [];
  const featured = !searching && pos && first ? first : null;
  // Buscando: primero los nuestros y luego, aparte, los de Google Maps que aún no tenemos (un toque y a calificar).
  const listed = featured ? rest : (places ?? []);
  const ours = searching ? listed.filter((p) => !isGoogle(p as PlaceHit)) : listed;
  const fromGoogle = searching ? listed.filter((p) => isGoogle(p as PlaceHit)) : [];

  return (
    <main className="flow">
      <div style={{ display: "flex", flexDirection: "column", gap: 16 }}>
        <div className="flow-head">
          {flow.modal ? (
            <button type="button" aria-label={t("common.close")} className="circle" onClick={flow.close}>
              <Close />
            </button>
          ) : (
            <Link href="/inicio" aria-label={t("common.close")} className="circle">
              <Close />
            </Link>
          )}
          <span className="eyebrow">{t("rate.step", { n: 1 })}</span>
          <span className="spacer" />
        </div>
        <h1 className="h1" style={{ fontSize: 40 }}>
          {t("rate.whereTitle")}
        </h1>
        <label className="search">
          <Search />
          <input type="search" placeholder={t("rate.searchPlaceholder")} aria-label={t("rate.searchPlaceholder")} value={query} onChange={(e) => search(e.target.value)} />
        </label>
      </div>

      {!searching && <MiniMap />}

      <div style={{ paddingTop: 18, display: "flex", flexDirection: "column", gap: 10 }}>
        {error && <p className="error">{error}</p>}
        {places === null && <p className="muted" style={{ margin: 0 }}>{t("rate.searchingNear")}</p>}
        {featured && <Nearest p={featured} />}
        {ours.map((p) => (
          <PlaceRow key={p.place_id ?? `cafe-${p.id}`} p={p} />
        ))}
        {fromGoogle.length > 0 && (
          <>
            <span className="eyebrow" style={{ marginTop: 8 }}>
              {t("google.title")}
            </span>
            {fromGoogle.map((p) => (
              <PlaceRow key={p.place_id ?? `cafe-${p.id}`} p={p} />
            ))}
          </>
        )}

        {adding ? (
          <AddPlace onCancel={() => setAdding(false)} onCreated={(cafe) => go(rateHref({ ...cafe, distance_m: 0 }))} />
        ) : (
          <button type="button" className="add-btn" onClick={() => setAdding(true)}>
            <Plus />
            {t("rate.notHere")}
          </button>
        )}
      </div>
    </main>
  );
}
