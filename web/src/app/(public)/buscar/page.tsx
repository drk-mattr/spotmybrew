import type { Metadata } from "next";
import Link from "next/link";
import { getToken, publicApi } from "@/lib/api";
import type { DrinkResult, MapCafe } from "@/lib/types";
import { KIND, KINDS, kindLabel, kindOf, parseKind, type Kind } from "@/lib/kinds";
import { getT } from "@/i18n/server";
import { getViewer } from "@/lib/viewer";
import { getLoc, locQuery } from "@/lib/location";
import PeopleResults, { GoogleResults } from "@/components/people/PeopleResults";
import type { Person } from "@/components/people/PersonRow";
import { SuggestionsList } from "@/components/people/Suggestions";
import { PeopleGroup } from "@/components/search/Groups";
import { isGoogle, mergeById, ourPlaces, type PlaceHit } from "@/lib/places";
import { calificaciones, rating } from "@/lib/format";
import { loginHref } from "@/lib/links";
import KindIcon from "@/components/KindIcon";
import Distance from "@/components/Distance";
import MiniMap from "@/components/MiniMap";
import { Search } from "@/components/Icons";

type Props = { searchParams: Promise<{ q?: string; kind?: string; tab?: string }> };

export async function generateMetadata({ searchParams }: Props): Promise<Metadata> {
  const { q } = await searchParams;
  const t = await getT();
  return { title: q ? `“${q}”` : t("search.title"), robots: { index: false } };
}

const fold = (s: string) => s.normalize("NFD").replace(/\p{Diacritic}/gu, "").toLowerCase().trim();

// "Ver todos": lugares por nombre y bebidas (GET /v1/drinks/search) con mapa al lado en escritorio.
export default async function BuscarPage({ searchParams }: Props) {
  const { q: raw, kind: rawKind, tab: rawTab } = await searchParams;
  const tab = rawTab === "personas" ? "personas" : "todo";
  const q = (typeof raw === "string" ? raw : "").trim().slice(0, 80);
  const kind: Kind | null = parseKind(rawKind);
  const loc = await getLoc();
  const t = await getT();
  const qs = locQuery(loc, { q, ...(kind ? { kind } : {}) });
  const [map, found, drinks, token, people, me] = await Promise.all([
    q && tab === "todo" ? publicApi<{ items: MapCafe[] }>(loc ? `/v1/cafes/map?${locQuery(loc, { radius_m: "20000" })}` : "/v1/cafes/map?city=tijuana") : null,
    // Los nuestros de cualquier ciudad que coinciden por nombre (por distancia si hay ubicación): buscar es global.
    q && tab === "todo" ? publicApi<{ items: PlaceHit[] }>(`/v1/places/search?${qs}`) : null,
    q.length >= 2 && tab === "todo" ? publicApi<{ items: DrinkResult[] }>(`/v1/drinks/search?${qs}`) : null,
    getToken(),
    q ? publicApi<{ items: Person[] }>(`/v1/users/search?${new URLSearchParams({ q, limit: tab === "personas" ? "20" : "4" })}`) : null,
    getViewer(),
  ]);
  const viewer = me ? { id: me.id, username: me.username } : null;
  const tabHref = (to: "todo" | "personas") => `/buscar?${new URLSearchParams({ ...(q ? { q } : {}), ...(to === "personas" ? { tab: to } : kind ? { kind } : {}) })}`;
  const words = fold(q).split(/\s+/).filter(Boolean);
  const near = (map?.items ?? []).filter((c) => (!kind || c.kind === kind) && words.length > 0 && words.every((w) => fold(c.name).includes(w)));
  const places = mergeById(near, ourPlaces(found?.items ?? []).filter((c) => !kind || c.kind === kind));
  const drinkItems = drinks?.items ?? [];
  const points = [...places, ...drinkItems.map((r) => ({ ...r.cafe, kind: kindOf(r.cafe.kind) }))].filter((p, i, all) => all.findIndex((x) => x.id === p.id) === i);
  const href = (k: Kind | null) => `/buscar?${new URLSearchParams({ q, ...(k ? { kind: k } : {}) })}`;
  const rate = token ? "/calificar" : loginHref("/calificar");

  return (
    <div className="wrap two-col explore-layout">
      <main className="col-main">
        <div className="page" style={{ gap: 14 }}>
          <h1 className="h1 page-title">{q ? <>“{q}”</> : t("search.title")}</h1>
          <form action="/buscar" className="search" role="search">
            <Search size={18} />
            <input type="search" name="q" defaultValue={q} placeholder={tab === "personas" ? t("people.search") : t("home.searchSite")} aria-label={tab === "personas" ? t("people.search") : t("home.searchSite")} autoFocus={!q} />
            {kind && tab === "todo" && <input type="hidden" name="kind" value={kind} />}
            {tab === "personas" && <input type="hidden" name="tab" value="personas" />}
          </form>
          <nav className="pills" aria-label={t("search.what")}>
            <Link href={tabHref("todo")} aria-current={tab === "todo" ? "page" : undefined}>
              {t("people.tabPlaces")}
            </Link>
            <Link href={tabHref("personas")} aria-current={tab === "personas" ? "page" : undefined}>
              {t("people.tabPeople")}
            </Link>
          </nav>
          {tab === "todo" && (
          <nav className="kind-chips" aria-label={t("map.kindFilter")}>
            <Link href={href(null)} className="kind-chip" aria-current={!kind ? "page" : undefined} style={{ ["--k" as string]: "var(--ink)" }}>
              {t("home.filterAll")}
            </Link>
            {KINDS.map((k) => (
              <Link key={k} href={href(k)} className="kind-chip" aria-current={kind === k ? "page" : undefined} style={{ ["--k" as string]: KIND[k].color }}>
                <KindIcon kind={k} size={15} />
                {kindLabel(t, k)}
              </Link>
            ))}
          </nav>
          )}
        </div>

        {/* Caja vacía con sesión: gente que te podría interesar (contrato v8). */}
        {!q && tab === "personas" && viewer && <SuggestionsList />}

        {q && tab === "personas" && (
          <div className="list" style={{ gap: 12 }}>
            <span className="eyebrow">{people ? `${t("home.groupPeople")} · ${t("common.people", { count: people.items.length })}` : t("home.groupPeople")}</span>
            <div className="people-card">
              <PeopleResults key={q} people={people?.items ?? []} viewer={viewer} query={q} />
            </div>
          </div>
        )}

        {q && tab === "todo" && (
          <div className="list" style={{ gap: 22 }}>
            {places.length > 0 && (
              <section className="result-group">
                <span className="eyebrow">{t("home.groupPlaces")}</span>
                {places.map((c) => (
                  <Link key={c.id} href={`/cafeterias/${c.id}`} className="row" style={{ ["--k" as string]: KIND[c.kind].color }}>
                    <div className="row-main">
                      <span className="row-name">{c.name}</span>
                      <span className="row-sub">
                        <span className="kind-tag" style={{ ["--k" as string]: KIND[c.kind].color }}>
                          <KindIcon kind={c.kind} size={12} width={2.4} />
                          {kindLabel(t, c.kind)}
                        </span>
                        {" · "}
                        {calificaciones(c.checkins_count, t)}
                        <Distance to={c} prefix=" · " />
                      </span>
                    </div>
                    <span className="row-rate">{rating(c.rating_avg)}</span>
                  </Link>
                ))}
              </section>
            )}

            <section className="result-group">
              <span className="eyebrow">{t("home.groupDrinks")}</span>
              {drinkItems.length === 0 ? (
                <div className="no-drink">
                  <p>{t("home.noDrink", { q })}</p>
                  <Link href={rate} className="head-btn">
                    {t("home.noDrinkCta")}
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
                            {kindLabel(t, k)}
                          </span>
                          {" · "}
                          {cafe.name}
                          <Distance to={cafe} prefix=" · " />
                        </span>
                      </div>
                      <span className="drink-score">
                        {drink.rating_avg != null ? <span className="drink-rate">{rating(drink.rating_avg)}</span> : <span className="drink-unrated">—</span>}
                        <span className="drink-count">{drink.rating_avg != null ? calificaciones(drink.checkins_count, t) : t("home.drinkUnrated")}</span>
                      </span>
                    </Link>
                  );
                })
              )}
            </section>

            {people && people.items.length > 0 && (
              <div className="result-group people-group">
                <PeopleGroup people={people.items} seeAll={tabHref("personas")} />
              </div>
            )}
            <div className="result-group">
              <GoogleResults query={q} kind={kind} loggedIn={Boolean(token)} initial={found && q.length >= 3 ? found.items.filter(isGoogle) : null} />
            </div>
          </div>
        )}
      </main>
      {tab === "todo" && points.length > 0 && (
        <aside className="col-side">
          <div className="side-card sticky-map" aria-label={t("search.mapLabel")}>
            <MiniMap points={points} linkToPlace />
          </div>
        </aside>
      )}
    </div>
  );
}
