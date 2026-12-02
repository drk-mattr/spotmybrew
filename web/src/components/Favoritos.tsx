"use client";

import Link from "next/link";
import { useState } from "react";
import { clientApi } from "@/lib/client";
import { FAVS, MENU } from "@/lib/copy";
import { calificaciones, rating } from "@/lib/format";
import { KIND, kindOf } from "@/lib/kinds";
import type { Cafe, DrinkResult } from "@/lib/types";
import FavButton from "./FavButton";
import KindIcon from "./KindIcon";

type CafePage = { items: Cafe[]; next_before: number | null };
type DrinkPage = { items: DrinkResult[]; next_before: number | null };
type Tab = "lugares" | "bebidas";

// "FAVORITOS" en mi perfil (son privados): pestañas Lugares · Bebidas. Quitar uno deja la fila con el marcador
// vacío para poder deshacerlo; desaparece al recargar.
export default function Favoritos({ cafes: firstCafes, drinks: firstDrinks }: { cafes: CafePage; drinks: DrinkPage }) {
  const [tab, setTab] = useState<Tab>(firstCafes.items.length === 0 && firstDrinks.items.length > 0 ? "bebidas" : "lugares");
  const [cafes, setCafes] = useState(firstCafes);
  const [drinks, setDrinks] = useState(firstDrinks);
  const [busy, setBusy] = useState(false);

  async function more() {
    setBusy(true);
    try {
      if (tab === "lugares" && cafes.next_before != null) {
        const page = await clientApi<CafePage>(`/me/favorites?type=cafe&before=${cafes.next_before}`);
        setCafes((c) => ({ items: [...c.items, ...page.items], next_before: page.next_before }));
      } else if (tab === "bebidas" && drinks.next_before != null) {
        const page = await clientApi<DrinkPage>(`/me/favorites?type=drink&before=${drinks.next_before}`);
        setDrinks((d) => ({ items: [...d.items, ...page.items], next_before: page.next_before }));
      }
    } finally {
      setBusy(false);
    }
  }

  const next = tab === "lugares" ? cafes.next_before : drinks.next_before;

  return (
    <section className="favs" aria-label={FAVS.title}>
      <div className="favs-head">
        <span className="eyebrow">{FAVS.title}</span>
        <div className="favs-tabs" role="tablist">
          {(["lugares", "bebidas"] as Tab[]).map((t) => (
            <button key={t} type="button" role="tab" aria-selected={tab === t} onClick={() => setTab(t)}>
              {t === "lugares" ? FAVS.places : FAVS.drinks}
              <span>{t === "lugares" ? cafes.items.length : drinks.items.length}</span>
            </button>
          ))}
        </div>
      </div>
      {tab === "lugares" ? (
        cafes.items.length === 0 ? (
          <p className="favs-empty">{FAVS.emptyPlaces}</p>
        ) : (
          <ul className="favs-list">
            {cafes.items.map((c) => {
              const kind = kindOf(c.kind);
              return (
                <li key={c.id} className="row fav-row" style={{ ["--k" as string]: KIND[kind].color }}>
                  <Link href={`/cafeterias/${c.id}`} className="fav-row-main">
                    <span className="hist-tile">
                      {/* eslint-disable-next-line @next/next/no-img-element */}
                      {c.photo_url ? <img src={c.photo_url} alt="" loading="lazy" /> : <KindIcon kind={kind} size={22} width={2} />}
                    </span>
                    <span className="row-main">
                      <span className="row-name">{c.name}</span>
                      <span className="row-sub">{[KIND[kind].label, c.rating_avg != null ? calificaciones(c.checkins_count) : MENU.unrated].join(" · ")}</span>
                    </span>
                    {c.rating_avg != null && <span className="row-rate">{rating(c.rating_avg)}</span>}
                  </Link>
                  <FavButton type="cafe" id={c.id} favorited loggedIn />
                </li>
              );
            })}
          </ul>
        )
      ) : drinks.items.length === 0 ? (
        <p className="favs-empty">{FAVS.emptyDrinks}</p>
      ) : (
        <ul className="favs-list">
          {drinks.items.map(({ drink, cafe }) => {
            const kind = kindOf(cafe.kind);
            return (
              <li key={drink.id} className="row fav-row" style={{ ["--k" as string]: KIND[kind].color }}>
                <Link href={`/cafeterias/${cafe.id}?bebida=${encodeURIComponent(drink.name)}`} className="fav-row-main">
                  <span className="hist-tile">
                    <KindIcon kind={kind} size={22} width={2} />
                  </span>
                  <span className="row-main">
                    <span className="row-name">{drink.name}</span>
                    <span className="row-sub">{cafe.name}</span>
                  </span>
                  {drink.rating_avg != null ? <span className="row-rate">{rating(drink.rating_avg)}</span> : <span className="drink-unrated">—</span>}
                </Link>
                <FavButton type="drink" id={drink.id} favorited loggedIn />
              </li>
            );
          })}
        </ul>
      )}
      {next != null && (
        <button type="button" className="see-all favs-more" onClick={more} disabled={busy}>
          {FAVS.more}
        </button>
      )}
    </section>
  );
}
