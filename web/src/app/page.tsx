import type { Metadata } from "next";
import { publicApi } from "@/lib/api";
import { getViewer, toViewer } from "@/lib/viewer";
import { getT } from "@/i18n/server";
import type { Checkin, MapCafe, Page, TopResult } from "@/lib/types";
import { toMapCafe } from "@/lib/cafes";
import { getLoc, locQuery } from "@/lib/location";
import { DEFAULT_AREA } from "@/lib/loc";
import SiteHeader from "@/components/SiteHeader";
import Mapa from "@/screens/Mapa";

export async function generateMetadata(): Promise<Metadata> {
  const t = await getT();
  return { description: t("meta.description"), alternates: { canonical: "/" } };
}

// Portada pública: el mapa con lo mejor cerca de ti (o de Tijuana si no hay ubicación). ?q= viene de la búsqueda del header.
export default async function Home({ searchParams }: { searchParams: Promise<{ q?: string }> }) {
  const { q } = await searchParams;
  const query = typeof q === "string" ? q.slice(0, 80) : "";
  const loc = await getLoc();
  // Con tu ubicación: el ranking de lo que hay a 25 km y lo último que se calificó a 50 km.
  // Sin ella, como siempre: Tijuana.
  const [top, map, feed, me] = await Promise.all([
    loc ? publicApi<TopResult>(`/v1/cafes/top?${locQuery(loc, { radius_km: "25" })}`) : null,
    loc ? null : publicApi<{ items: MapCafe[] }>("/v1/cafes/map?city=tijuana"),
    publicApi<Page<Checkin>>(loc ? `/v1/feed?${locQuery(loc, { scope: "nearby", radius_km: "50" })}` : "/v1/feed?scope=city"),
    getViewer(),
  ]);
  const cafes = top ? top.items.map(toMapCafe) : (map?.items ?? []);

  return (
    <>
      <SiteHeader onMap query={query} />
      <Mapa
        key={query}
        cafes={cafes}
        recent={feed?.items ?? []}
        viewer={toViewer(me)}
        initialQuery={query}
        area={loc ? (top?.items.length ? (top.area_name ?? null) : null) : DEFAULT_AREA}
        recentArea={loc ? (feed?.items.length ? (feed.area_name ?? null) : null) : DEFAULT_AREA}
        loc={loc}
      />
    </>
  );
}

