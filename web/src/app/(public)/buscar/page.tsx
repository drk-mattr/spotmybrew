import type { Metadata } from "next";
import Link from "next/link";
import { getToken, publicApi } from "@/lib/api";
import type { DrinkResult, MapCafe } from "@/lib/types";
import { KIND, KINDS, kindOf, parseKind, type Kind } from "@/lib/kinds";
import { HOME } from "@/lib/copy";
import { calificaciones, rating } from "@/lib/format";
import { loginHref } from "@/lib/links";
import KindIcon from "@/components/KindIcon";
import Distance from "@/components/Distance";
import MiniMap from "@/components/MiniMap";
import { Search } from "@/components/Icons";

type Props = { searchParams: Promise<{ q?: string; kind?: string }> };

export async function generateMetadata({ searchParams }: Props): Promise<Metadata> {
  const { q } = await searchParams;
  return { title: q ? `“${q}” en Tijuana` : "Buscar", robots: { index: false } };
}

const fold = (s: string) => s.normalize("NFD").replace(/\p{Diacritic}/gu, "").toLowerCase().trim();

// "Ver todos": lugares por nombre y bebidas (GET /v1/drinks/search) con mapa al lado en escritorio.
export default async function BuscarPage({ searchParams }: Props) {
  const { q: raw, kind: rawKind } = await searchParams;
  const q = (typeof raw === "string" ? raw : "").trim().slice(0, 80);
  const kind: Kind | null = parseKind(rawKind);
  const qs = new URLSearchParams({ q, ...(kind ? { kind } : {}) });
  const [map, drinks, token] = await Promise.all([
    q ? publicApi<{ items: MapCafe[] }>("/v1/cafes/map?city=tijuana") : null,
    q.length >= 2 ? publicApi<{ items: DrinkResult[] }>(`/v1/drinks/search?${qs}`) : null,
    getToken(),
  ]);
  const words = fold(q).split(/\s+/).filter(Boolean);
  const places = (map?.items ?? []).filter((c) => (!kind || c.kind === kind) && words.length > 0 && words.every((w) => fold(c.name).includes(w)));
  const drinkItems = drinks?.items ?? [];
  const points = [...places, ...drinkItems.map((r) => ({ ...r.cafe, kind: kindOf(r.cafe.kind) }))].filter((p, i, all) => all.findIndex((x) => x.id === p.id) === i);
  const href = (k: Kind | null) => `/buscar?${new URLSearchParams({ q, ...(k ? { kind: k } : {}) })}`;
  const rate = token ? "/calificar" : loginHref("/calificar");

  return (
    <div className="wrap two-col explore-layout">
      <main className="col-main">
        <div className="page" style={{ gap: 14 }}>
          <h1 className="h1 page-title">{q ? <>“{q}”</> : "Buscar"}</h1>
          <form action="/buscar" className="search" role="search">
            <Search size={18} />
            <input type="search" name="q" defaultValue={q} placeholder={HOME.search} aria-label={HOME.search} autoFocus={!q} />
            {kind && <input type="hidden" name="kind" value={kind} />}
          </form>
          <nav className="kind-chips" aria-label="Tipo de lugar">
            <Link href={href(null)} className="kind-chip" aria-current={!kind ? "page" : undefined} style={{ ["--k" as string]: "var(--ink)" }}>
              {HOME.filters.all}
            </Link>
            {KINDS.map((k) => (
              <Link key={k} href={href(k)} className="kind-chip" aria-current={kind === k ? "page" : undefined} style={{ ["--k" as string]: KIND[k].color }}>
                <KindIcon kind={k} size={15} />
                {KIND[k].label}
              </Link>
            ))}
          </nav>
        </div>

        {q && (
          <div className="list" style={{ gap: 22 }}>
            {places.length > 0 && (
              <section className="result-group">
                <span className="eyebrow">{HOME.groupPlaces}</span>
                {places.map((c) => (
                  <Link key={c.id} href={`/cafeterias/${c.id}`} className="row" style={{ ["--k" as string]: KIND[c.kind].color }}>
                    <div className="row-main">
                      <span className="row-name">{c.name}</span>
                      <span className="row-sub">
                        <span className="kind-tag" style={{ ["--k" as string]: KIND[c.kind].color }}>
                          <KindIcon kind={c.kind} size={12} width={2.4} />
                          {KIND[c.kind].label}
                        </span>
                        {" · "}
                        {calificaciones(c.checkins_count)}
                        <Distance to={c} prefix=" · " />
                      </span>
                    </div>
                    <span className="row-rate">{rating(c.rating_avg)}</span>
                  </Link>
                ))}
              </section>
            )}

            <section className="result-group">
              <span className="eyebrow">{HOME.groupDrinks}</span>
              {drinkItems.length === 0 ? (
                <div className="no-drink">
                  <p>{HOME.noDrink(q)}</p>
                  <Link href={rate} className="head-btn">
                    {HOME.noDrinkCta}
                  </Link>
                </div>
              ) : (
                drinkItems.map(({ drink, cafe }) => {
                  const k = kindOf(cafe.kind);
                  return (
                    <Link key={drink.id} href={`/cafeterias/${cafe.id}?bebida=${encodeURIComponent(drink.name)}`} className="row drink-card" style={{ ["--k" as string]: KIND[k].color }}>
                      <div className="row-main">
                        <span className="row-name">{drink.name}</span>
                        <span className="row-sub">
                          <span className="kind-tag" style={{ ["--k" as string]: KIND[k].color }}>
                            <KindIcon kind={k} size={12} width={2.4} />
                            {KIND[k].label}
                          </span>
                          {" · "}
                          {cafe.name}
                          <Distance to={cafe} prefix=" · " />
                        </span>
                      </div>
                      <span className="drink-score">
                        {drink.rating_avg != null ? <span className="drink-rate">{rating(drink.rating_avg)}</span> : <span className="drink-unrated">—</span>}
                        <span className="drink-count">{drink.rating_avg != null ? calificaciones(drink.checkins_count) : HOME.drinkUnrated}</span>
                      </span>
                    </Link>
                  );
                })
              )}
            </section>
          </div>
        )}
      </main>
      {points.length > 0 && (
        <aside className="col-side">
          <div className="side-card sticky-map" aria-label="Mapa de resultados">
            <MiniMap points={points} linkToPlace />
          </div>
        </aside>
      )}
    </div>
  );
}
