"use client";

import Link from "next/link";
import { useRouter } from "next/navigation";
import { useState } from "react";
import type { Drink } from "@/lib/types";
import { useT } from "@/i18n/client";
import { calificaciones, rating } from "@/lib/format";
import { clientApi } from "@/lib/client";
import { loginHref } from "@/lib/links";
import { Plus } from "./Icons";
import FavButton from "./FavButton";

// Menú del lugar: bebidas con su calificación. Con sesión se puede agregar una bebida sin calificarla.
export default function DrinkMenu({ cafeRef, drinks, rateBase, loggedIn, highlight }: { cafeRef: string; drinks: Drink[]; rateBase: string; loggedIn: boolean; highlight?: string }) {
  const router = useRouter();
  const t = useT();
  const [adding, setAdding] = useState(false);
  const [name, setName] = useState("");
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const here = `/cafeterias/${encodeURIComponent(cafeRef)}`;
  const norm = (s: string) => s.normalize("NFD").replace(/\p{Diacritic}/gu, "").toLowerCase().trim();

  async function add() {
    setBusy(true);
    setError(null);
    try {
      await clientApi<Drink>(`/cafes/${encodeURIComponent(cafeRef)}/drinks`, { method: "POST", body: JSON.stringify({ name: name.trim() }) });
      setName("");
      setAdding(false);
      router.refresh();
    } catch (e) {
      setError(e instanceof Error ? e.message : t("google.failed"));
    } finally {
      setBusy(false);
    }
  }

  return (
    <section className="drink-menu" aria-label={t("menu.title")}>
      <span className="eyebrow">
        {t("menu.title")} {drinks.length > 0 && <span className="photo-count">{drinks.length}</span>}
      </span>
      {drinks.length === 0 ? (
        <p className="muted" style={{ margin: 0, fontSize: 14 }}>
          {t("menu.empty")}
        </p>
      ) : (
        <ul className="menu-list">
          {drinks.map((d) => {
            const rate = `${rateBase}&drink=${encodeURIComponent(d.name)}`;
            return (
              <li key={d.id} className="menu-row" data-on={highlight && norm(highlight) === norm(d.name) ? "" : undefined}>
                <span className="menu-main">
                  <span className="menu-name">{d.name}</span>
                  <span className="menu-sub">{d.rating_avg != null ? calificaciones(d.checkins_count, t) : t("menu.unrated")}</span>
                </span>
                {d.rating_avg != null && <span className="menu-rate">★ {rating(d.rating_avg)}</span>}
                <FavButton type="drink" id={d.id} favorited={d.favorited} loggedIn={loggedIn} />
                <Link href={loggedIn ? rate : loginHref(rate)} className="menu-cta">
                  {t("menu.rate")}
                </Link>
              </li>
            );
          })}
        </ul>
      )}
      {adding ? (
        <form
          className="menu-add"
          onSubmit={(e) => {
            e.preventDefault();
            if (name.trim().length >= 2) add();
          }}
        >
          <input className="input" autoFocus maxLength={60} value={name} onChange={(e) => setName(e.target.value)} placeholder={t("menu.addPlaceholder")} aria-label={t("menu.addPlaceholder")} />
          <button className="head-btn" disabled={busy || name.trim().length < 2}>
            {t("menu.addButton")}
          </button>
          {error && <p className="error">{error}</p>}
        </form>
      ) : loggedIn ? (
        <button type="button" className="add-btn" onClick={() => setAdding(true)}>
          <Plus />
          {t("menu.add")}
        </button>
      ) : (
        <Link href={loginHref(here)} className="add-btn" style={{ textDecoration: "none" }}>
          <Plus />
          {t("menu.add")}
        </Link>
      )}
    </section>
  );
}
