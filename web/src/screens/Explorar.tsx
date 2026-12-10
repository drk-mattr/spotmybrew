import Link from "next/link";
import type { Cafe } from "@/lib/types";
import { cafeHref } from "@/lib/links";
import { calificaciones, rating } from "@/lib/format";
import Distance from "@/components/Distance";
import KindIcon from "@/components/KindIcon";
import { KIND, KINDS, kindLabel, type Kind } from "@/lib/kinds";
import { getT } from "@/i18n/server";
import type { T } from "@/i18n/translate";

export type ExplorarTab = "top" | "cerca";

function Sub({ cafe, t }: { cafe: Cafe; t: T }) {
  return (
    <span className="row-sub">
      {calificaciones(cafe.checkins_count, t)}
      <Distance to={{ lat: cafe.lat, lng: cafe.lng }} known={cafe.distance_m} prefix=" · " />
    </span>
  );
}

// Toggle Top/Cerca y debajo los chips de tipo. El ranking siempre es por tipo (café o cerveza).
export async function Tabs({ tab, kind = "coffee", area }: { tab: ExplorarTab; kind?: Kind; area?: string | null }) {
  const t = await getT();
  const href = (to: ExplorarTab, k: Kind) => `/explorar?tab=${to}&kind=${k}`;
  return (
    <div className="page">
      <h1 className="h1" style={{ fontSize: 40 }}>
        {area ? t("explore.bestOf", { area }) : t("explore.bestNear")}
      </h1>
      <nav className="pills" aria-label={t("nav.explore")}>
        <Link href={href("top", kind)} aria-current={tab === "top" ? "page" : undefined}>
          {area ? t("explore.topArea", { area }) : t("explore.top")}
        </Link>
        <Link href={href("cerca", kind)} aria-current={tab === "cerca" ? "page" : undefined}>
          {t("explore.near")}
        </Link>
      </nav>
      <nav className="kind-chips" aria-label={t("map.kindFilter")}>
        {KINDS.map((k) => (
          <Link key={k} href={href(tab, k)} className="kind-chip" aria-current={kind === k ? "page" : undefined} style={{ ["--k" as string]: KIND[k].color }}>
            <KindIcon kind={k} size={15} />
            {kindLabel(t, k)}
          </Link>
        ))}
      </nav>
    </div>
  );
}

export async function TopList({ items }: { items: Cafe[] }) {
  const t = await getT();
  if (items.length === 0) return <p className="empty">{t("explore.empty")}</p>;
  const [first, ...rest] = items;

  return (
    <>
      <Link href={cafeHref(first)} className="top1">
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
            <Sub cafe={first} t={t} />
          </div>
          <span className="d" style={{ fontSize: 28, color: "var(--star)" }}>
            {rating(first.rating_avg)}
          </span>
        </div>
      </Link>

      {rest.map((cafe, i) => (
        <Link key={cafe.id} href={cafeHref(cafe)} className="row rank-row">
          <div className="rank-tile">{cafe.rank ?? i + 2}</div>
          <div className="row-main" style={{ gap: 2 }}>
            <span className="row-name">{cafe.name}</span>
            <Sub cafe={cafe} t={t} />
          </div>
          <span className="row-rate">{rating(cafe.rating_avg)}</span>
        </Link>
      ))}

      <p style={{ margin: "4px 4px 0", fontSize: 12, lineHeight: 1.5, color: "var(--muted)" }}>
        {t("home.rankingNote")}
      </p>
    </>
  );
}
