"use client";

import Link from "next/link";
import type { MapCafe } from "@/lib/types";
import { cafeHref } from "@/lib/links";
import { KIND, kindLabel } from "@/lib/kinds";
import { useT } from "@/i18n/client";
import { calificaciones, rating } from "@/lib/format";
import KindIcon from "./KindIcon";
import MiniMap from "./MiniMap";

// Tarjeta lateral: mapa chico + los mejores lugares de la ciudad (feed y perfil en escritorio).
export default function TopPlaces({ items, area }: { items: MapCafe[]; area?: string | null }) {
  const t = useT();
  if (items.length === 0) return null;
  const title = area ? t("home.rankingTitleArea", { area: area.toUpperCase() }) : t("home.rankingTitle");
  return (
    <section className="side-card" aria-label={title}>
      <Link href="/" className="side-map" aria-label={t("map.seeFullMap")}>
        <MiniMap points={items} />
        <span className="side-map-cta">{t("map.seeMap")}</span>
      </Link>
      <div className="side-list">
        <span className="eyebrow">{title}</span>
        {items.map((c, i) => (
          <Link key={c.id} href={cafeHref(c)} className="side-row" style={{ ["--k" as string]: KIND[c.kind].color }}>
            <span className="side-num">{i + 1}</span>
            <span className="side-main">
              <span className="side-name">{c.name}</span>
              <span className="side-sub">
                <KindIcon kind={c.kind} size={12} width={2.4} /> {kindLabel(t, c.kind)} · {calificaciones(c.checkins_count, t)}
              </span>
            </span>
            <span className="side-rate">{rating(c.rating_avg)}</span>
          </Link>
        ))}
      </div>
    </section>
  );
}
