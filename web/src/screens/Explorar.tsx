import Link from "next/link";
import type { Cafe } from "@/lib/types";
import { calificaciones, rating } from "@/lib/format";
import Distance from "@/components/Distance";
import KindIcon from "@/components/KindIcon";
import { KIND, KINDS, type Kind } from "@/lib/kinds";

export type ExplorarTab = "top" | "cerca";

function Sub({ cafe }: { cafe: Cafe }) {
  return (
    <span className="row-sub">
      {calificaciones(cafe.checkins_count)}
      <Distance to={{ lat: cafe.lat, lng: cafe.lng }} known={cafe.distance_m} prefix=" · " />
    </span>
  );
}

// Toggle Top/Cerca y debajo los chips de tipo. El ranking siempre es por tipo (café o cerveza).
export function Tabs({ tab, kind = "coffee", area }: { tab: ExplorarTab; kind?: Kind; area?: string | null }) {
  const href = (t: ExplorarTab, k: Kind) => `/explorar?tab=${t}&kind=${k}`;
  return (
    <div className="page">
      <h1 className="h1" style={{ fontSize: 40 }}>
        {area ? `Lo mejor de ${area}` : "Lo mejor cerca de ti"}
      </h1>
      <nav className="pills" aria-label="Explorar">
        <Link href={href("top", kind)} aria-current={tab === "top" ? "page" : undefined}>
          {area ? `Top ${area}` : "Top"}
        </Link>
        <Link href={href("cerca", kind)} aria-current={tab === "cerca" ? "page" : undefined}>
          Cerca de ti
        </Link>
      </nav>
      <nav className="kind-chips" aria-label="Tipo de lugar">
        {KINDS.map((k) => (
          <Link key={k} href={href(tab, k)} className="kind-chip" aria-current={kind === k ? "page" : undefined} style={{ ["--k" as string]: KIND[k].color }}>
            <KindIcon kind={k} size={15} />
            {KIND[k].label}
          </Link>
        ))}
      </nav>
    </div>
  );
}

export function TopList({ items }: { items: Cafe[] }) {
  if (items.length === 0) return <p className="empty">Todavía no hay lugares calificados.</p>;
  const [first, ...rest] = items;

  return (
    <>
      <Link href={`/cafeterias/${first.id}`} className="top1">
        {first.photo_url ? (
          // eslint-disable-next-line @next/next/no-img-element
          <img src={first.photo_url} alt="" />
        ) : (
          <span className="top1-ph" style={{ ["--k" as string]: KIND[first.kind ?? "coffee"].color }}>
            <KindIcon kind={first.kind ?? "coffee"} size={56} width={1.6} />
          </span>
        )}
        <span className="top1-num">
          {first.rank ?? 1}
        </span>
        <div className="top1-bar">
          <div style={{ display: "flex", flexDirection: "column", gap: 2, minWidth: 0 }}>
            <span className="d" style={{ fontSize: 22 }}>
              {first.name}
            </span>
            <Sub cafe={first} />
          </div>
          <span className="d" style={{ fontSize: 28, color: "var(--star)" }}>
            {rating(first.rating_avg)}
          </span>
        </div>
      </Link>

      {rest.map((cafe, i) => (
        <Link key={cafe.id} href={`/cafeterias/${cafe.id}`} className="row rank-row">
          <div className="rank-tile">{cafe.rank ?? i + 2}</div>
          <div className="row-main" style={{ gap: 2 }}>
            <span className="row-name">{cafe.name}</span>
            <Sub cafe={cafe} />
          </div>
          <span className="row-rate">{rating(cafe.rating_avg)}</span>
        </Link>
      ))}

      <p style={{ margin: "4px 4px 0", fontSize: 12, lineHeight: 1.5, color: "var(--muted)" }}>
        El ranking pesa cuántas calificaciones tiene cada lugar: una sola de 5 no le gana a muchas de 4.6.
      </p>
    </>
  );
}
