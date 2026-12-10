"use client";

import Link from "next/link";
import { useEffect, useMemo, useRef, useState } from "react";
import { clientApi, readLoc } from "@/lib/client";
import { useT } from "@/i18n/client";
import { calificaciones, rating } from "@/lib/format";
import { KIND, kindLabel, kindOf } from "@/lib/kinds";
import { mergeById, usePeopleSearch, usePlaceSearch } from "@/lib/search";
import type { DrinkResult, MapCafe } from "@/lib/types";
import { cafeHref } from "@/lib/links";
import KindIcon from "../KindIcon";
import { Search } from "../Icons";
import { GoogleGroup, PeopleGroup } from "./Groups";

const fold = (s: string) => s.normalize("NFD").replace(/\p{Diacritic}/gu, "").toLowerCase().trim();

// Lugares calificados de la zona: se piden una vez por página, al empezar a escribir (respuesta inmediata).
// Los de otras ciudades llegan de /v1/places/search: la búsqueda es global.
// Con tu ubicación aproximada, los de 20 km a la redonda; sin ella, los de Tijuana.
let placesOnce: Promise<MapCafe[]> | null = null;
const loadPlaces = () =>
  (placesOnce ??= clientApi<{ items: MapCafe[] }>(
    ((loc) => (loc ? `/cafes/map?lat=${loc.lat}&lng=${loc.lng}&radius_m=20000` : "/cafes/map?city=tijuana"))(readLoc()),
  )
    .then((r) => r.items)
    .catch(() => {
      placesOnce = null;
      return [];
    }));

// Búsqueda del header (escritorio): mientras escribes muestra LUGARES · BEBIDAS · PERSONAS · EN GOOGLE MAPS.
// Enter (o sin JS) lleva a /buscar con todos los resultados.
export default function SiteSearch({ initial = "", loggedIn }: { initial?: string; loggedIn: boolean }) {
  const t = useT();
  const [q, setQ] = useState(initial);
  const [open, setOpen] = useState(false);
  const [places, setPlaces] = useState<MapCafe[]>([]);
  const [drinks, setDrinks] = useState<DrinkResult[] | null>(null);
  const box = useRef<HTMLFormElement>(null);
  const term = q.trim();
  const active = open && term.length >= 2;
  const people = usePeopleSearch(active ? term : "", 4);
  const [loc] = useState(readLoc);
  // Por nombre en cualquier ciudad (API); se suman a los de la zona ya cargados.
  const found = usePlaceSearch(active ? term : "", { pos: loc });
  const google = { data: found.google, loading: found.loading };

  useEffect(() => {
    if (!active) return;
    let alive = true;
    loadPlaces().then((items) => alive && setPlaces(items));
    const timer = setTimeout(async () => {
      try {
        const res = await clientApi<{ items: DrinkResult[] }>(`/drinks/search?${new URLSearchParams({ q: term, ...(loc ? { lat: String(loc.lat), lng: String(loc.lng) } : {}) })}`);
        if (alive) setDrinks(res.items);
      } catch {
        if (alive) setDrinks([]);
      }
    }, 250);
    return () => {
      alive = false;
      clearTimeout(timer);
    };
  }, [active, term, loc]);

  useEffect(() => {
    if (!open) return;
    const onClick = (e: MouseEvent) => !box.current?.contains(e.target as Node) && setOpen(false);
    const onKey = (e: KeyboardEvent) => e.key === "Escape" && setOpen(false);
    document.addEventListener("click", onClick);
    document.addEventListener("keydown", onKey);
    return () => {
      document.removeEventListener("click", onClick);
      document.removeEventListener("keydown", onKey);
    };
  }, [open]);

  const matches = useMemo(() => {
    const words = fold(term).split(/\s+/).filter(Boolean);
    const near = words.length ? places.filter((c) => words.every((w) => fold(c.name).includes(w))) : [];
    return words.length ? mergeById(near, found.ours).slice(0, 4) : [];
  }, [places, term, found.ours]);
  // Los de Google que ya salieron como nuestros no se repiten.
  const googleItems = (google.data ?? []).filter((g) => !matches.some((m) => fold(m.name) === fold(g.name))).slice(0, 4);
  const close = () => setOpen(false);

  return (
    <form action="/buscar" className="search site-search" role="search" ref={box} onSubmit={close}>
      <Search size={18} />
      <input
        type="search"
        name="q"
        value={q}
        onChange={(e) => {
          setQ(e.target.value);
          setOpen(true);
        }}
        onFocus={() => setOpen(true)}
        placeholder={t("home.searchSite")}
        aria-label={t("home.searchSite")}
        autoComplete="off"
        role="combobox"
        aria-expanded={active}
        aria-controls="site-search-pop"
      />
      {active && (
        <div className="site-search-pop" id="site-search-pop">
          {matches.length > 0 && (
            <section className="sr-group" aria-label={t("home.groupPlaces")}>
              <span className="eyebrow group-title">{t("home.groupPlaces")}</span>
              <ul className="sr-list">
                {matches.map((c) => (
                  <li key={c.id}>
                    <Link href={cafeHref(c)} className="sr-person" onClick={close} style={{ ["--k" as string]: KIND[c.kind].color }}>
                      <span className="sr-icon solid">
                        <KindIcon kind={c.kind} size={18} width={2.2} />
                      </span>
                      <span className="sr-main">
                        <span className="sr-name">{c.name}</span>
                        <span className="sr-sub">{[kindLabel(t, c.kind), calificaciones(c.checkins_count, t)].join(" · ")}</span>
                      </span>
                      <span className="ri-rate" style={{ fontSize: 18 }}>
                        {rating(c.rating_avg)}
                      </span>
                    </Link>
                  </li>
                ))}
              </ul>
            </section>
          )}
          {drinks && drinks.length > 0 && (
            <section className="sr-group" aria-label={t("home.groupDrinks")}>
              <span className="eyebrow group-title">{t("home.groupDrinks")}</span>
              <ul className="sr-list">
                {drinks.slice(0, 4).map(({ drink, cafe }) => {
                  const kind = kindOf(cafe.kind);
                  return (
                    <li key={drink.id}>
                      <Link href={cafeHref(cafe, { bebida: drink.name })} className="sr-person" onClick={close} style={{ ["--k" as string]: KIND[kind].color }}>
                        <span className="sr-icon solid">
                          <KindIcon kind={kind} size={18} width={2.2} />
                        </span>
                        <span className="sr-main">
                          <span className="sr-name">{drink.name}</span>
                          <span className="sr-sub">{cafe.name}</span>
                        </span>
                        <span className="ri-rate" style={{ fontSize: 18 }}>
                          {drink.rating_avg != null ? rating(drink.rating_avg) : "—"}
                        </span>
                      </Link>
                    </li>
                  );
                })}
              </ul>
            </section>
          )}
          <PeopleGroup people={people.data ?? []} onNavigate={close} seeAll={(people.data?.length ?? 0) >= 4 ? `/buscar?${new URLSearchParams({ q: term, tab: "personas" })}` : undefined} />
          <GoogleGroup items={googleItems} loading={google.loading && !google.data} loggedIn={loggedIn} onNavigate={close} />
          <Link href={`/buscar?q=${encodeURIComponent(term)}`} className="see-all" onClick={close}>
            {t("home.seeAll", { q: term })} →
          </Link>
        </div>
      )}
    </form>
  );
}
