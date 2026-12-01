"use client";

import dynamic from "next/dynamic";
import Link from "next/link";
import { useCallback, useEffect, useMemo, useRef, useState } from "react";
import type { Checkin, MapCafe } from "@/lib/types";
import { KIND, KINDS, kindOf, type Kind } from "@/lib/kinds";
import { BRAND, HOME, TAGLINE } from "@/lib/copy";
import { calificaciones, distance, metersBetween, rating, timeAgo } from "@/lib/format";
import { loginHref, rateHref } from "@/lib/links";
import { getPosition } from "@/lib/client";
import Avatar from "@/components/Avatar";
import KindIcon from "@/components/KindIcon";
import Stars from "@/components/Stars";
import { Close, Search } from "@/components/Icons";

// maplibre-gl solo en el navegador: no entra al bundle del servidor (Worker).
const MapView = dynamic(() => import("@/components/MapView"), { ssr: false, loading: () => <div className="map-canvas" /> });

type Filter = "all" | Kind;
type Viewer = { id: number; username: string | null; display_name: string | null; avatar_url?: string } | null;
type Pos = { lat: number; lng: number };
type Ranked = MapCafe & { pos: number };

const fold = (s: string) => s.normalize("NFD").replace(/\p{Diacritic}/gu, "").toLowerCase().trim();

function Photo({ src, kind, alt = "" }: { src: string | null | undefined; kind: Kind; alt?: string }) {
  return (
    <span className="ph" data-kind={kind} style={{ ["--k" as string]: KIND[kind].color }}>
      {/* eslint-disable-next-line @next/next/no-img-element */}
      {src ? <img src={src} alt={alt} loading="lazy" /> : <KindIcon kind={kind} size={26} width={1.8} />}
    </span>
  );
}

function NearIcon() {
  return (
    <svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2.2" strokeLinecap="round" aria-hidden="true">
      <circle cx="12" cy="12" r="7" />
      <circle cx="12" cy="12" r="2.5" fill="currentColor" stroke="none" />
      <path d="M12 2v3M12 19v3M2 12h3M19 12h3" />
    </svg>
  );
}

function Chips({ filter, setFilter, counts }: { filter: Filter; setFilter: (f: Filter) => void; counts: Record<Filter, number> }) {
  return (
    <div className="kind-chips" role="tablist" aria-label="Tipo de lugar">
      {(["all", ...KINDS] as Filter[]).map((f) => (
        <button
          key={f}
          type="button"
          role="tab"
          aria-selected={filter === f}
          className="kind-chip"
          style={f !== "all" ? { ["--k" as string]: KIND[f].color } : undefined}
          onClick={() => setFilter(f)}
        >
          {f !== "all" && <KindIcon kind={f} size={15} />}
          {HOME.filters[f]}
          <span className="kind-chip-n">{counts[f]}</span>
        </button>
      ))}
    </div>
  );
}

function RankItem({ cafe, on, hover, me, onSelect, onHover }: { cafe: Ranked; on: boolean; hover: boolean; me: Pos | null; onSelect: (id: number) => void; onHover: (id: number | null) => void }) {
  const d = me ? distance(metersBetween(me, cafe)) : "";
  return (
    <li>
      <button
        type="button"
        className="rank-item"
        data-on={on || undefined}
        data-hover={hover || undefined}
        style={{ ["--k" as string]: KIND[cafe.kind].color }}
        onClick={() => onSelect(cafe.id)}
        onMouseEnter={() => onHover(cafe.id)}
        onMouseLeave={() => onHover(null)}
        aria-pressed={on}
      >
        <span className="ri-num">{cafe.pos}</span>
        <Photo src={cafe.photo_url} kind={cafe.kind} />
        <span className="ri-main">
          <span className="ri-name">{cafe.name}</span>
          <span className="ri-sub">
            <span className="ri-kind">
              <KindIcon kind={cafe.kind} size={12} width={2.4} />
              {KIND[cafe.kind].label}
            </span>
            {" · "}
            {calificaciones(cafe.checkins_count)}
            {d && ` · ${d}`}
          </span>
        </span>
        <span className="ri-rate">{rating(cafe.rating_avg)}</span>
      </button>
    </li>
  );
}

function Recent({ items, className }: { items: Checkin[]; className: string }) {
  if (items.length === 0) return null;
  return (
    <section className={className} aria-label={HOME.nowTitle}>
      <span className="eyebrow">
        <span className="live" aria-hidden="true" />
        {HOME.nowTitle}
      </span>
      <div className="recent-row">
        {items.map((c) => {
          const kind = kindOf(c.cafe.kind);
          return (
            <Link key={c.id} href={`/cafeterias/${c.cafe.id}`} className="recent">
              <Photo src={c.photo_url} kind={kind} />
              <span className="recent-main">
                <span className="recent-line">
                  <b>@{c.user.username ?? "alguien"}</b> en <b>{c.cafe.name}</b>
                </span>
                <span className="recent-sub">
                  <span className="recent-rate">★ {rating(c.rating)}</span>
                  {c.drink && ` · ${c.drink}`} · {timeAgo(c.created_at).replace(/^hace /, "")}
                </span>
              </span>
            </Link>
          );
        })}
      </div>
    </section>
  );
}

function PlaceCard({ cafe, viewer, me, onClose }: { cafe: MapCafe; viewer: Viewer; me: Pos | null; onClose: () => void }) {
  const rate = rateHref(cafe);
  const d = me ? distance(metersBetween(me, cafe)) : "";
  return (
    <article className="place-card" style={{ ["--k" as string]: KIND[cafe.kind].color }} aria-label={cafe.name}>
      <div className="pc-photo">
        <Photo src={cafe.photo_url} kind={cafe.kind} alt={`Foto de ${cafe.name}`} />
        <button type="button" className="pc-close" onClick={onClose} aria-label={HOME.close}>
          <Close size={18} />
        </button>
        <span className="pc-chips">
          <span className="pc-kind">
            <KindIcon kind={cafe.kind} size={13} width={2.4} />
            {KIND[cafe.kind].label}
          </span>
          <span className="pc-rank">{HOME.rankIn(cafe.rank)}</span>
        </span>
      </div>
      <div className="pc-body">
        <div className="pc-head">
          <h2 className="pc-name">{cafe.name}</h2>
          {(cafe.address || d) && <span className="pc-addr">{[cafe.address, d && `a ${d}`].filter(Boolean).join(" · ")}</span>}
        </div>
        <div className="pc-score">
          <span className="pc-num">{rating(cafe.rating_avg)}</span>
          <span className="pc-meta">
            <Stars value={cafe.rating_avg} size={16} />
            <span>{calificaciones(cafe.checkins_count)}</span>
          </span>
        </div>
        <div className="pc-actions">
          <Link href={`/cafeterias/${cafe.id}`} className="pc-btn dark">
            {HOME.see(cafe.kind)}
          </Link>
          <Link href={viewer ? rate : loginHref(rate)} className="pc-btn">
            {HOME.rateHere}
          </Link>
        </div>
      </div>
    </article>
  );
}

export default function Mapa({ cafes, recent, viewer }: { cafes: MapCafe[]; recent: Checkin[]; viewer: Viewer }) {
  const [filter, setFilter] = useState<Filter>("all");
  const [query, setQuery] = useState("");
  const [selected, setSelected] = useState<number | null>(null);
  const [hovered, setHovered] = useState<number | null>(null);
  const [me, setMe] = useState<Pos | null>(null);
  const [locating, setLocating] = useState(false);
  const [toast, setToast] = useState<string | null>(null);
  const [full, setFull] = useState(false);
  const listRef = useRef<HTMLOListElement>(null);
  const sheetRef = useRef<HTMLDivElement>(null);
  const drag = useRef<{ y: number; moved: boolean } | null>(null);

  const counts = useMemo(
    () => ({ all: cafes.length, coffee: cafes.filter((c) => c.kind === "coffee").length, beer: cafes.filter((c) => c.kind === "beer").length }),
    [cafes],
  );
  // El número en la lista es la posición dentro del filtro; buscar no lo cambia.
  const ranked = useMemo<Ranked[]>(() => cafes.filter((c) => filter === "all" || c.kind === filter).map((c, i) => ({ ...c, pos: i + 1 })), [cafes, filter]);
  const visible = useMemo(() => {
    const q = fold(query);
    return q ? ranked.filter((c) => fold(c.name).includes(q)) : ranked;
  }, [ranked, query]);
  const current = visible.find((c) => c.id === selected) ?? null;
  const recentShown = useMemo(() => recent.filter((c) => filter === "all" || kindOf(c.cafe.kind) === filter).slice(0, 10), [recent, filter]);

  const select = useCallback((id: number | null) => {
    setSelected(id);
    if (id != null) setFull(false);
  }, []);

  // Al elegir un pin, la fila correspondiente se asoma en la lista (escritorio).
  useEffect(() => {
    if (selected == null) return;
    // Solo se desplaza la lista (scrollIntoView movería también la portada, que es overflow: hidden).
    const row = listRef.current?.querySelector<HTMLElement>("[data-on]");
    const box = row?.closest<HTMLElement>(".panel-scroll");
    if (!row || !box || !window.matchMedia("(min-width: 900px)").matches) return;
    const top = row.getBoundingClientRect().top - box.getBoundingClientRect().top + box.scrollTop;
    if (top < box.scrollTop || top + row.offsetHeight > box.scrollTop + box.clientHeight) box.scrollTo({ top: top - 12, behavior: "smooth" });
  }, [selected]);

  useEffect(() => {
    if (!toast) return;
    const t = setTimeout(() => setToast(null), 4000);
    return () => clearTimeout(t);
  }, [toast]);

  async function locate() {
    setLocating(true);
    try {
      setMe(await getPosition());
    } catch (e) {
      setToast(e instanceof Error ? e.message : "No pudimos ubicarte");
    } finally {
      setLocating(false);
    }
  }

  // Hoja inferior en móvil: tocar o arrastrar el encabezado la abre o la baja.
  function grabStart(e: React.PointerEvent) {
    drag.current = { y: e.clientY, moved: false };
    (e.currentTarget as HTMLElement).setPointerCapture(e.pointerId);
  }
  function grabMove(e: React.PointerEvent) {
    const d = drag.current;
    if (!d || !sheetRef.current) return;
    const dy = e.clientY - d.y;
    if (Math.abs(dy) > 6) d.moved = true;
    if (d.moved) sheetRef.current.style.setProperty("--drag", `${dy}px`);
  }
  function grabEnd(e: React.PointerEvent) {
    const d = drag.current;
    drag.current = null;
    sheetRef.current?.style.removeProperty("--drag");
    if (!d) return;
    const dy = e.clientY - d.y;
    if (!d.moved) setFull((f) => !f);
    else if (dy < -40) setFull(true);
    else if (dy > 40) setFull(false);
  }

  return (
    <div className="home" data-selected={current ? "" : undefined} data-full={full || undefined}>
      <MapView cafes={visible} selected={current?.id ?? null} hovered={hovered} me={me} onSelect={select} onHover={setHovered} />

      <div className="panel">
        <header className="panel-head">
          <div className="brand-row">
            <Link href="/" className="brand" aria-label={`${BRAND}, inicio`}>
              <span className="brand-dot" aria-hidden="true" />
              <span className="brand-text">
                <span className="brand-name">{BRAND}</span>
                <span className="brand-tag">{TAGLINE}</span>
              </span>
            </Link>
            {viewer ? (
              <Link href="/inicio" className="head-btn ghost" aria-label={HOME.myFeed}>
                <Avatar user={viewer} size={28} accent />
                <span>{HOME.myFeed}</span>
              </Link>
            ) : (
              <Link href="/entrar" className="head-btn">
                {HOME.enter}
              </Link>
            )}
          </div>
          <div className="search-row">
            <label className="search map-search">
              <Search size={18} />
              <input type="search" placeholder={HOME.search} aria-label={HOME.search} value={query} onChange={(e) => setQuery(e.target.value)} />
            </label>
            <button type="button" className="near-btn" onClick={locate} disabled={locating} aria-label={HOME.near} title={HOME.near}>
              <NearIcon />
              <span className="near-label">{locating ? HOME.nearBusy : HOME.near}</span>
            </button>
          </div>
          <Chips filter={filter} setFilter={setFilter} counts={counts} />
        </header>

        <div className="panel-body" ref={sheetRef}>
          <div className="sheet-grab" onPointerDown={grabStart} onPointerMove={grabMove} onPointerUp={grabEnd} onPointerCancel={grabEnd}>
            <span className="grabber" aria-hidden="true" />
            <div className="list-head">
              <span className="eyebrow">{HOME.rankingTitle}</span>
              <span className="list-count">{HOME.places(visible.length)}</span>
            </div>
          </div>
          <div className="panel-scroll">
            {visible.length === 0 ? (
              <p className="list-empty">{query ? HOME.noResults(query) : HOME.empty}</p>
            ) : (
              <ol className="rank-list" ref={listRef}>
                {visible.map((c) => (
                  <RankItem key={c.id} cafe={c} on={c.id === current?.id} hover={c.id === hovered} me={me} onSelect={select} onHover={setHovered} />
                ))}
              </ol>
            )}
            <p className="rank-note">{HOME.rankingNote}</p>
            <Recent items={recentShown} className="recent-sheet" />
            {!viewer && (
              <div className="join">
                <p>{HOME.cta}</p>
                <Link href="/entrar" className="head-btn">
                  {HOME.ctaButton}
                </Link>
              </div>
            )}
          </div>
        </div>
      </div>

      <Recent items={recentShown} className="recent-float" />

      {current && <PlaceCard key={current.id} cafe={current} viewer={viewer} me={me} onClose={() => select(null)} />}

      {toast && (
        <div className="toast" role="status">
          {toast}
        </div>
      )}
    </div>
  );
}
