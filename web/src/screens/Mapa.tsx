"use client";

import dynamic from "next/dynamic";
import Link from "next/link";
import { useCallback, useEffect, useMemo, useRef, useState } from "react";
import type { Cafe, Checkin, Drink, DrinkResult, MapCafe } from "@/lib/types";
import { KIND, KINDS, kindLabel, kindOf, type Kind } from "@/lib/kinds";
import { BRAND, DEFAULT_RADIUS, TAGLINE, radiusLabel } from "@/lib/copy";
import { useT } from "@/i18n/client";
import { calificaciones, distance, metersBetween, rating, timeAgo } from "@/lib/format";
import { loginHref, rateHref } from "@/lib/links";
import { clientApi, getPosition, knownPosition } from "@/lib/client";
import Avatar from "@/components/Avatar";
import NotificationBell from "@/components/NotificationBell";
import MessagesButton from "@/components/chat/MessagesButton";
import KindIcon from "@/components/KindIcon";
import AppDownload from "@/components/AppDownload";
import BrandLogo from "@/components/BrandLogo";
import Stars from "@/components/Stars";
import { Bookmark, Close, Search } from "@/components/Icons";
import FavButton from "@/components/FavButton";
import RadiusChips from "@/components/RadiusChips";
import { GoogleGroup, PeopleGroup } from "@/components/search/Groups";
import { fetchArea, type Area } from "@/lib/area";
import { TIJUANA } from "@/lib/mapkit";
import { usePeopleSearch, usePlaceSearch, type PlaceHit } from "@/lib/search";
import { getToggle, useTogglesVersion } from "@/lib/toggles";
import type { User } from "@/lib/types";

// maplibre-gl solo en el navegador: no entra al bundle del servidor (Worker).
const MapView = dynamic(() => import("@/components/MapView"), { ssr: false, loading: () => <div className="map-canvas" /> });

type Filter = "all" | Kind | "fav";
const TJ = { lat: TIJUANA[1], lng: TIJUANA[0] };
// Favorito según lo último que hiciste en esta página (o lo que trajo el API).
const isFav = (c: MapCafe) => getToggle(`cafe:${c.id}`)?.on ?? Boolean(c.favorited);
type Viewer = { id: number; username: string | null; display_name: string | null; avatar_url?: string; unread?: number; unreadMessages?: number } | null;
type Pos = { lat: number; lng: number };
// pos: lugar en la lista del filtro; null si llegó de la búsqueda global (otra ciudad).
type Ranked = MapCafe & { pos: number | null };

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

function Chips({ filter, setFilter, counts, withFav }: { filter: Filter; setFilter: (f: Filter) => void; counts: Record<Filter, number>; withFav: boolean }) {
  const t = useT();
  return (
    <div className="kind-chips" role="tablist" aria-label={t("map.kindFilter")}>
      {(["all", ...KINDS] as ("all" | Kind)[]).map((f) => (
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
          {f === "all" ? t("home.filterAll") : kindLabel(t, f)}
          <span className="kind-chip-n">{counts[f]}</span>
        </button>
      ))}
      {withFav && (
        <button type="button" role="tab" aria-selected={filter === "fav"} className="kind-chip fav-chip" onClick={() => setFilter(filter === "fav" ? "all" : "fav")}>
          <Bookmark size={14} width={2.3} filled={filter === "fav"} />
          {t("favs.filter")}
          <span className="kind-chip-n">{counts.fav}</span>
        </button>
      )}
    </div>
  );
}

function RankItem({
  cafe,
  on,
  hover,
  me,
  onSelect,
  onHover,
  inArea = false,
  loggedIn = false,
}: {
  cafe: Ranked;
  on: boolean;
  hover: boolean;
  me: Pos | null;
  onSelect: (id: number) => void;
  onHover: (id: number | null) => void;
  inArea?: boolean;
  loggedIn?: boolean;
}) {
  const t = useT();
  const d = inArea && cafe.distance_m != null ? distance(cafe.distance_m) : me ? distance(metersBetween(me, cafe)) : "";
  const unrated = cafe.rating_avg == null;
  return (
    <li className="rank-li">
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
        {!inArea && <span className="ri-num">{cafe.pos ?? "·"}</span>}
        <Photo src={cafe.photo_url} kind={cafe.kind} />
        <span className="ri-main">
          <span className="ri-name">{cafe.name}</span>
          <span className="ri-sub">
            <span className="ri-kind">
              <KindIcon kind={cafe.kind} size={12} width={2.4} />
              {kindLabel(t, cafe.kind)}
            </span>
            {" · "}
            {unrated ? t("area.unrated") : calificaciones(cafe.checkins_count, t)}
            {d && !inArea && ` · ${d}`}
          </span>
        </span>
        {inArea ? (
          <span className="ri-end">
            <span className="ri-rate" data-unrated={unrated || undefined}>
              {rating(cafe.rating_avg)}
            </span>
            <span className="ri-dist">{d}</span>
          </span>
        ) : (
          <span className="ri-rate">{rating(cafe.rating_avg)}</span>
        )}
      </button>
      {loggedIn && <FavButton type="cafe" id={cafe.id} favorited={cafe.favorited} loggedIn className="ri-fav" />}
    </li>
  );
}

function Recent({ items, className, area }: { items: Checkin[]; className: string; area?: string | null }) {
  const t = useT();
  if (items.length === 0) return null;
  const title = area ? t("home.nowTitleArea", { area: area.toUpperCase() }) : t("home.nowTitle");
  return (
    <section className={className} aria-label={title}>
      <span className="eyebrow">
        <span className="live" aria-hidden="true" />
        {title}
      </span>
      <div className="recent-row">
        {items.map((c) => {
          const kind = kindOf(c.cafe.kind);
          return (
            <Link key={c.id} href={`/cafeterias/${c.cafe.id}`} className="recent">
              <Photo src={c.photo_url} kind={kind} />
              <span className="recent-main">
                <span className="recent-line">
                  {c.user.username ? <b>@{c.user.username}</b> : <b>{t("common.someone")}</b>} {t("map.at")} <b>{c.cafe.name}</b>
                </span>
                <span className="recent-sub">
                  <span className="recent-rate">★ {rating(c.rating)}</span>
                  {c.drink && ` · ${c.drink}`} · {timeAgo(c.created_at, t)}
                </span>
              </span>
            </Link>
          );
        })}
      </div>
    </section>
  );
}

function PlaceCard({ cafe, viewer, me, drink, onClose, rankArea }: { cafe: MapCafe; viewer: Viewer; me: Pos | null; drink?: Drink | null; onClose: () => void; rankArea?: string | null }) {
  const t = useT();
  const rate = rateHref(cafe) + (drink ? `&drink=${encodeURIComponent(drink.name)}` : "");
  const d = me ? distance(metersBetween(me, cafe)) : "";
  return (
    <article className="place-card" style={{ ["--k" as string]: KIND[cafe.kind].color }} aria-label={cafe.name}>
      <div className="pc-photo">
        <Photo src={cafe.photo_url} kind={cafe.kind} alt={t("map.photoOf", { name: cafe.name })} />
        <button type="button" className="pc-close" onClick={onClose} aria-label={t("common.close")}>
          <Close size={18} />
        </button>
        <span className="pc-chips">
          <span className="pc-kind">
            <KindIcon kind={cafe.kind} size={13} width={2.4} />
            {kindLabel(t, cafe.kind)}
          </span>
          {cafe.rank != null && <span className="pc-rank">{cafe.city_name ?? rankArea ? t("home.rankIn", { rank: cafe.rank, city: (cafe.city_name ?? rankArea ?? "").toUpperCase() }) : `#${cafe.rank}`}</span>}
        </span>
      </div>
      <div className="pc-body">
        <div className="pc-head">
          <h2 className="pc-name">{cafe.name}</h2>
          {(cafe.address || d) && <span className="pc-addr">{[cafe.address, d && t("map.away", { distance: d })].filter(Boolean).join(" · ")}</span>}
          {cafe.rating_avg == null && <span className="pc-unrated">{t("area.unrated")}</span>}
        </div>
        {drink && (
          <div className="pc-drink">
            <span className="pc-drink-name">{drink.name}</span>
            <span className="pc-drink-meta">
              {drink.rating_avg != null ? <b>★ {rating(drink.rating_avg)}</b> : null}
              {drink.rating_avg != null ? t("home.drinkAt", { count: drink.checkins_count }) : t("home.drinkUnrated")}
            </span>
          </div>
        )}
        <div className="pc-score">
          <span className="pc-num">{rating(cafe.rating_avg)}</span>
          <span className="pc-meta">
            <Stars value={cafe.rating_avg} size={16} />
            <span>{calificaciones(cafe.checkins_count, t)}</span>
          </span>
        </div>
        <div className="pc-actions">
          <Link href={`/cafeterias/${cafe.id}${drink ? `?bebida=${encodeURIComponent(drink.name)}` : ""}`} className="pc-btn dark">
            {t("home.see")}
          </Link>
          <Link href={viewer ? rate : loginHref(rate)} className="pc-btn">
            {t("home.rateHere")}
          </Link>
          <FavButton type="cafe" id={cafe.id} favorited={cafe.favorited} loggedIn={Boolean(viewer)} className="pc-fav" />
        </div>
      </div>
    </article>
  );
}

// Resultado de bebida: la bebida con su calificación en ese lugar, y el lugar con tipo y distancia.
function DrinkRow({ item, me, on, onSelect }: { item: DrinkResult; me: Pos | null; on: boolean; onSelect: (r: DrinkResult) => void }) {
  const t = useT();
  const { drink, cafe } = item;
  const kind = kindOf(cafe.kind);
  const d = cafe.distance_m != null ? distance(cafe.distance_m) : me ? distance(metersBetween(me, cafe)) : "";
  return (
    <li>
      <button type="button" className="drink-row" data-on={on || undefined} style={{ ["--k" as string]: KIND[kind].color }} onClick={() => onSelect(item)}>
        <span className="drink-main">
          <span className="drink-name">{drink.name}</span>
          <span className="drink-place">
            <span className="ri-kind">
              <KindIcon kind={kind} size={12} width={2.4} />
              {kindLabel(t, kind)}
            </span>
            {" · "}
            {cafe.name}
            {d && ` · ${d}`}
          </span>
        </span>
        <span className="drink-score">
          {drink.rating_avg != null ? <span className="drink-rate">{rating(drink.rating_avg)}</span> : <span className="drink-unrated">—</span>}
          <span className="drink-count">{drink.rating_avg != null ? calificaciones(drink.checkins_count, t) : t("home.drinkUnrated")}</span>
        </span>
      </button>
    </li>
  );
}

// Búsqueda en grupos: LUGARES (por nombre: lo cargado + global del API) y BEBIDAS (API). Fácil de sumar otro grupo.
function SearchResults({
  query,
  places,
  drinks,
  loading,
  viewer,
  me,
  selected,
  hovered,
  highlight,
  onSelect,
  onHover,
  onDrink,
  people,
  google,
  googleLoading,
}: {
  people: User[];
  google: PlaceHit[] | null;
  googleLoading: boolean;
  query: string;
  places: Ranked[];
  drinks: DrinkResult[] | null;
  loading: boolean;
  viewer: Viewer;
  me: Pos | null;
  selected: number | null;
  hovered: number | null;
  highlight: number | null;
  onSelect: (id: number) => void;
  onHover: (id: number | null) => void;
  onDrink: (r: DrinkResult) => void;
}) {
  const t = useT();
  const shownPlaces = places.slice(0, 6);
  const rate = viewer ? "/calificar" : loginHref("/calificar");
  return (
    <div className="search-results">
      {shownPlaces.length > 0 && (
        <section aria-label={t("home.groupPlaces")}>
          <span className="eyebrow group-title">{t("home.groupPlaces")}</span>
          <ol className="rank-list">
            {shownPlaces.map((c) => (
              <RankItem key={c.id} cafe={c} on={c.id === selected} hover={c.id === hovered} me={me} onSelect={onSelect} onHover={onHover} />
            ))}
          </ol>
        </section>
      )}
      <section aria-label={t("home.groupDrinks")}>
        <span className="eyebrow group-title">{t("home.groupDrinks")}</span>
        {drinks == null || (loading && drinks.length === 0) ? (
          <p className="list-empty">{t("home.searching")}</p>
        ) : drinks.length === 0 ? (
          <div className="no-drink">
            <p>{t("home.noDrink", { q: query })}</p>
            <Link href={rate} className="head-btn">
              {t("home.noDrinkCta")}
            </Link>
          </div>
        ) : (
          <ol className="rank-list">
            {drinks.slice(0, 8).map((r) => (
              <DrinkRow key={r.drink.id} item={r} me={me} on={r.drink.id === highlight} onSelect={onDrink} />
            ))}
          </ol>
        )}
      </section>
      <PeopleGroup people={people} seeAll={people.length >= 5 ? `/buscar?${new URLSearchParams({ q: query, tab: "personas" })}` : undefined} />
      <GoogleGroup items={google} loading={googleLoading} loggedIn={Boolean(viewer)} />
      <Link href={`/buscar?q=${encodeURIComponent(query)}`} className="see-all">
        {t("home.seeAll", { q: query })} →
      </Link>
    </div>
  );
}

const toMapCafe = (c: Cafe): MapCafe => ({
  id: c.id,
  kind: kindOf(c.kind),
  name: c.name,
  address: c.address,
  lat: c.lat,
  lng: c.lng,
  rating_avg: c.rating_avg,
  checkins_count: c.checkins_count,
  rank: null,
  photo_url: c.photo_url ?? null,
});

// Pocos lugares (la ciudad apenas empieza): bloque de bienvenida en lugar de espacio vacío.
function Intro({ viewer }: { viewer: Viewer }) {
  const t = useT();
  return (
    <section className="intro">
      <div className="intro-art" aria-hidden="true">
        <span className="intro-bubble" style={{ ["--k" as string]: KIND.coffee.color }}>
          <KindIcon kind="coffee" size={34} width={1.9} />
        </span>
        <span className="intro-bubble beer" style={{ ["--k" as string]: KIND.beer.color }}>
          <KindIcon kind="beer" size={34} width={1.9} />
        </span>
        <span className="intro-star">★</span>
      </div>
      <span className="intro-tag">{TAGLINE.toUpperCase()}</span>
      <h2 className="intro-title">{t("home.introTitle")}</h2>
      <p className="intro-text">{t("home.introText")}</p>
      <p className="intro-first">{t("home.introFirst")}</p>
      <Link href={viewer ? "/calificar" : loginHref("/calificar")} className="head-btn intro-btn">
        {viewer ? t("home.introCta") : t("home.introJoin")}
      </Link>
    </section>
  );
}

// `area`: nombre de la zona del ranking (area_name del API, o Tijuana sin ubicación); `recentArea`: la del feed.
// `loc`: tu ubicación aproximada (cookie); sin ella el mapa arranca en Tijuana y ofrece usar tu ubicación.
export default function Mapa({
  cafes,
  recent,
  viewer,
  initialQuery = "",
  area: areaName = null,
  recentArea = null,
  loc = null,
}: {
  cafes: MapCafe[];
  recent: Checkin[];
  viewer: Viewer;
  initialQuery?: string;
  area?: string | null;
  recentArea?: string | null;
  loc?: Pos | null;
}) {
  const t = useT();
  const [filter, setFilter] = useState<Filter>("all");
  const [query, setQuery] = useState(initialQuery);
  const [selected, setSelected] = useState<number | null>(null);
  const [hovered, setHovered] = useState<number | null>(null);
  const [me, setMe] = useState<Pos | null>(null);
  const [locating, setLocating] = useState(false);
  const [toast, setToast] = useState<string | null>(null);
  const [full, setFull] = useState(false);
  const [drinks, setDrinks] = useState<DrinkResult[] | null>(null);
  const [drinkLoading, setDrinkLoading] = useState(false);
  const [highlight, setHighlight] = useState<DrinkResult | null>(null);
  const [radius, setRadius] = useState(DEFAULT_RADIUS);
  const [area, setArea] = useState<Area | null>(null);
  const [areaBusy, setAreaBusy] = useState(false);
  // Centro del mapa después de que lo moviste (muestra "Buscar en esta zona").
  const [moved, setMoved] = useState<Pos | null>(null);
  const center = useRef<Pos>(loc ?? TJ);
  const favVersion = useTogglesVersion();
  const listRef = useRef<HTMLOListElement>(null);
  const sheetRef = useRef<HTMLDivElement>(null);
  const drag = useRef<{ y: number; moved: boolean } | null>(null);

  // Con búsqueda por radio la lista son los lugares del círculo (por distancia); si no, el ranking de la ciudad.
  const source = area ? area.items : cafes;
  const counts = useMemo(
    () => ({
      all: source.length,
      coffee: source.filter((c) => c.kind === "coffee").length,
      beer: source.filter((c) => c.kind === "beer").length,
      fav: favVersion >= 0 ? source.filter(isFav).length : 0,
    }),
    [source, favVersion],
  );
  // El número en la lista es la posición dentro del filtro; buscar no lo cambia.
  const ranked = useMemo<Ranked[]>(
    () => source.filter((c) => filter === "all" || (filter === "fav" ? favVersion >= 0 && isFav(c) : c.kind === filter)).map((c, i) => ({ ...c, pos: i + 1 })),
    [source, filter, favVersion],
  );
  const people = usePeopleSearch(query, 5);
  const placeSearch = usePlaceSearch(query, { pos: me ?? area?.center ?? loc, kind: filter === "coffee" || filter === "beer" ? filter : null });
  const google = { data: placeSearch.google, loading: placeSearch.loading };
  // Buscar es global: a los que coinciden aquí se suman los nuestros de cualquier ciudad (API, sin repetir id).
  // Solo con el radio activo (o en Favoritos) se queda en lo cargado.
  // Con "Cerca de mí" (sin radio) la lista se ordena por distancia (todo con datos públicos, sin pedir cuenta).
  const visible = useMemo<Ranked[]>(() => {
    const q = fold(query);
    const local = q ? ranked.filter((c) => fold(c.name).includes(q)) : ranked;
    const ids = new Set(local.map((c) => c.id));
    const global = q.length >= 2 && !area && filter !== "fav" ? placeSearch.ours.filter((c) => !ids.has(c.id) && (ids.add(c.id), true)).map((c) => ({ ...c, pos: null })) : [];
    const found = [...local, ...global];
    return me && !area ? found.sort((a, b) => metersBetween(me, a) - metersBetween(me, b)) : found;
  }, [ranked, query, me, area, filter, placeSearch.ours]);
  const googleItems = useMemo(() => (google.data ?? []).filter((g) => !visible.some((c) => fold(c.name) === fold(g.name))).slice(0, 5), [google.data, visible]);
  const searching = fold(query).length >= 2;
  // Bebidas: se buscan en el API con espera corta; la ubicación solo si ya habías dado permiso.
  useEffect(() => {
    const q = query.trim();
    let alive = true;
    const t = setTimeout(async () => {
      if (q.length < 2) return alive && setDrinks(null);
      setDrinkLoading(true);
      try {
        const pos = me ?? (await knownPosition());
        const qs = new URLSearchParams({ q, ...(filter !== "all" ? { kind: filter } : {}), ...(pos ? { lat: String(pos.lat), lng: String(pos.lng) } : {}) });
        const res = await clientApi<{ items: DrinkResult[] }>(`/drinks/search?${qs}`);
        if (alive) setDrinks(res.items);
      } catch {
        if (alive) setDrinks([]);
      } finally {
        if (alive) setDrinkLoading(false);
      }
    }, 250);
    return () => {
      alive = false;
      clearTimeout(t);
    };
  }, [query, filter, me]);
  // Pines: los lugares que coinciden por nombre más los que sirven la bebida buscada.
  const pins = useMemo(() => {
    if (!searching || !drinks || area) return visible;
    const ids = new Set(visible.map((c) => c.id));
    const extra = drinks.filter((r) => !ids.has(r.cafe.id) && (ids.add(r.cafe.id), true)).map((r) => cafes.find((c) => c.id === r.cafe.id) ?? toMapCafe(r.cafe));
    return [...visible, ...extra];
  }, [visible, drinks, searching, cafes, area]);
  const current = pins.find((c) => c.id === selected) ?? null;
  const highlighted = highlight && current && highlight.cafe.id === current.id ? highlight.drink : null;
  const pickDrink = useCallback((r: DrinkResult) => {
    setHighlight(r);
    setSelected(r.cafe.id);
    setFull(false);
  }, []);
  const sparse = cafes.length < 3;
  const recentShown = useMemo(() => recent.filter((c) => filter === "all" || kindOf(c.cafe.kind) === filter).slice(0, 10), [recent, filter]);

  const select = useCallback((id: number | null) => {
    setSelected(id);
    setHighlight(null);
    if (id != null) setFull(false);
  }, []);

  // Al elegir un pin, la fila correspondiente se asoma en la lista (escritorio).
  useEffect(() => {
    if (selected == null) return;
    // Solo se desplaza la lista (scrollIntoView movería también la portada, que es overflow: hidden).
    const row = listRef.current?.querySelector<HTMLElement>("[data-on]");
    const box = row?.closest<HTMLElement>(".panel-scroll");
    if (!row || !box || !window.matchMedia("(min-width: 640px)").matches) return;
    const top = row.getBoundingClientRect().top - box.getBoundingClientRect().top + box.scrollTop;
    if (top < box.scrollTop || top + row.offsetHeight > box.scrollTop + box.clientHeight) box.scrollTo({ top: top - 12, behavior: "smooth" });
  }, [selected]);

  useEffect(() => {
    if (!toast) return;
    const t = setTimeout(() => setToast(null), 4000);
    return () => clearTimeout(t);
  }, [toast]);

  // Busca todos los lugares dentro del círculo. Si falla, se queda lo que había.
  const searchArea = useCallback(async (at: Pos, r: number) => {
    setAreaBusy(true);
    try {
      const next = await fetchArea(at, r);
      setArea(next);
      setMoved(null);
      setSelected(null);
      setHighlight(null);
    } catch {
      setToast(t("area.failed"));
    } finally {
      setAreaBusy(false);
    }
  },[t]);

  // "Cerca de mí": tu ubicación y el radio elegido. Sin permiso, desde el centro de Tijuana.
  async function locate() {
    if (me) {
      setMe(null);
      setArea(null);
      return;
    }
    setLocating(true);
    try {
      const pos = await getPosition(t);
      setMe(pos);
      await searchArea(pos, radius);
    } catch {
      setToast(t("area.noLocation"));
      await searchArea(TJ, radius);
    } finally {
      setLocating(false);
    }
  }

  function pickRadius(r: number) {
    setRadius(r);
    searchArea(area?.center ?? me ?? moved ?? center.current, r);
  }

  const onMoveEnd = useCallback((c: Pos, byUser: boolean) => {
    center.current = c;
    if (byUser) setMoved(c);
  }, []);
  // El botón sale si moviste el mapa lejos del centro de la última búsqueda (o si aún no buscas por zona).
  const showZone = moved != null && !current && (!area || metersBetween(moved, area.center) > area.radius_m * 0.25);
  const nearMe = area != null && me != null && metersBetween(me, area.center) < 30;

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
    <div className="home" data-selected={current ? "" : undefined} data-full={full || undefined} data-sparse={sparse || undefined}>
      <MapView cafes={pins} selected={current?.id ?? null} hovered={hovered} me={me} onSelect={select} onHover={setHovered} area={area} onMoveEnd={onMoveEnd} center={loc} />

      {!loc && !me && !showZone && !current && !locating && (
        <button type="button" className="zone-btn loc-hint" onClick={locate}>
          <NearIcon />
          {t("home.noLocation")}
        </button>
      )}

      {showZone && (
        <button type="button" className="zone-btn" onClick={() => searchArea(moved, radius)} disabled={areaBusy}>
          <Search size={16} color="currentColor" width={2.4} />
          {areaBusy ? t("home.searching") : t("area.searchHere")}
        </button>
      )}

      <div className="panel">
        <header className="panel-head">
          <div className="brand-row">
            <Link href="/" className="brand" aria-label={t("nav.brandHome", { brand: BRAND })}>
              <BrandLogo size={40} className="brand-logo" decorative eager />
              <span className="brand-text">
                <span className="brand-name">{BRAND}</span>
                <span className="brand-tag">{TAGLINE}</span>
              </span>
            </Link>
            {viewer ? (
              <div className="brand-actions">
                <MessagesButton initial={viewer.unreadMessages ?? 0} />
                <NotificationBell initial={viewer.unread ?? 0} panel={false} />
                <Link href="/inicio" className="head-btn ghost" aria-label={t("home.myFeed")}>
                  <Avatar user={viewer} size={28} accent />
                  <span>{t("home.myFeed")}</span>
                </Link>
              </div>
            ) : (
              <Link href="/entrar" className="head-btn">
                {t("home.enter")}
              </Link>
            )}
          </div>
          <div className="search-row">
            <label className="search map-search">
              <Search size={18} />
              <input type="search" placeholder={t("home.search")} aria-label={t("home.search")} value={query} onChange={(e) => setQuery(e.target.value)} />
            </label>
            <button type="button" className="near-btn" onClick={locate} disabled={locating} aria-label={t("home.near")} aria-pressed={Boolean(me)} title={t("home.near")}>
              <NearIcon />
              <span className="near-label">{locating ? t("home.nearBusy") : t("home.near")}</span>
            </button>
          </div>
          <Chips filter={filter} setFilter={setFilter} counts={counts} withFav={Boolean(viewer)} />
        </header>

        <div className="panel-body" ref={sheetRef}>
          <div className="sheet-grab" onPointerDown={grabStart} onPointerMove={grabMove} onPointerUp={grabEnd} onPointerCancel={grabEnd}>
            <span className="grabber" aria-hidden="true" />
            <div className="list-head">
              <span className="eyebrow">{searching ? t("home.resultsTitle") : area ? (nearMe ? t("area.nearTitle") : t("area.title")) : me ? t("home.nearTitle") : areaName ? t("home.rankingTitleArea", { area: areaName.toUpperCase() }) : t("home.rankingTitle")}</span>
              {!searching && area ? (
                <span className="list-count area-count" aria-live="polite">
                  {t("area.count", { count: visible.length, radius: radiusLabel(area.radius_m) })}
                  {" · "}
                  <button type="button" className="link-btn radius-clear" onClick={() => setArea(null)} onPointerDown={(e) => e.stopPropagation()}>
                    {t("area.clear")}
                  </button>
                </span>
              ) : (
                !searching && visible.length > 0 && <span className="list-count">{t("common.places", { count: visible.length })}</span>
              )}
            </div>
          </div>
          <div className="radius-bar">
            <RadiusChips value={area?.radius_m ?? radius} active={Boolean(area)} busy={areaBusy} onPick={pickRadius} />
          </div>
          <div className="panel-scroll">
            {searching ? (
              <SearchResults
                query={query.trim()}
                places={visible}
                drinks={drinks}
                loading={drinkLoading}
                viewer={viewer}
                me={me}
                selected={current?.id ?? null}
                hovered={hovered}
                highlight={highlighted?.id ?? null}
                onSelect={select}
                onHover={setHovered}
                onDrink={pickDrink}
                people={people.data ?? []}
                google={googleItems}
                googleLoading={google.loading && !google.data}
              />
            ) : visible.length === 0 ? (
              area ? (
                <p className="list-empty">{t("area.empty", { radius: radiusLabel(area.radius_m) })}</p>
              ) : filter === "fav" ? (
                <p className="list-empty">{t("favs.emptyMap")}</p>
              ) : null
            ) : (
              <ol className="rank-list" ref={listRef} data-near={me ? "" : undefined}>
                {visible.map((c) => (
                  <RankItem key={c.id} cafe={c} on={c.id === current?.id} hover={c.id === hovered} me={me} onSelect={select} onHover={setHovered} inArea={Boolean(area)} loggedIn={Boolean(viewer)} />
                ))}
              </ol>
            )}
            {searching || area ? null : sparse ? <Intro viewer={viewer} /> : <p className="rank-note">{t("home.rankingNote")}</p>}
            <Recent items={recentShown} className="recent-sheet" area={recentArea} />
            {!viewer && !sparse && (
              <div className="join">
                <p>{t("home.cta")}</p>
                <Link href="/entrar" className="head-btn">
                  {t("home.ctaButton")}
                </Link>
              </div>
            )}
            <AppDownload card />
          </div>
        </div>
      </div>

      <Recent items={recentShown} className="recent-float" area={recentArea} />

      {current && <PlaceCard key={current.id} cafe={current} viewer={viewer} me={me} drink={highlighted} onClose={() => select(null)} rankArea={areaName} />}

      {toast && (
        <div className="toast" role="status">
          {toast}
        </div>
      )}
    </div>
  );
}
