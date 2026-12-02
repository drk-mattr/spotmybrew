import Link from "next/link";
import type { MapCafe } from "@/lib/types";
import { KIND } from "@/lib/kinds";
import { HOME } from "@/lib/copy";
import { calificaciones, rating } from "@/lib/format";
import KindIcon from "./KindIcon";
import MiniMap from "./MiniMap";

// Tarjeta lateral: mapa chico + los mejores lugares de la ciudad (feed y perfil en escritorio).
export default function TopPlaces({ items, area }: { items: MapCafe[]; area?: string | null }) {
  if (items.length === 0) return null;
  return (
    <section className="side-card" aria-label={HOME.rankingTitle(area)}>
      <Link href="/" className="side-map" aria-label="Ver el mapa completo">
        <MiniMap points={items} />
        <span className="side-map-cta">Ver mapa</span>
      </Link>
      <div className="side-list">
        <span className="eyebrow">{HOME.rankingTitle(area)}</span>
        {items.map((c, i) => (
          <Link key={c.id} href={`/cafeterias/${c.id}`} className="side-row" style={{ ["--k" as string]: KIND[c.kind].color }}>
            <span className="side-num">{i + 1}</span>
            <span className="side-main">
              <span className="side-name">{c.name}</span>
              <span className="side-sub">
                <KindIcon kind={c.kind} size={12} width={2.4} /> {KIND[c.kind].label} · {calificaciones(c.checkins_count)}
              </span>
            </span>
            <span className="side-rate">{rating(c.rating_avg)}</span>
          </Link>
        ))}
      </div>
    </section>
  );
}
