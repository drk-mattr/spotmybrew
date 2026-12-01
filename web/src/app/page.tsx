import type { Metadata } from "next";
import { publicApi } from "@/lib/api";
import { getViewer, toViewer } from "@/lib/viewer";
import { HOME } from "@/lib/copy";
import type { Checkin, MapCafe, Page } from "@/lib/types";
import SiteHeader from "@/components/SiteHeader";
import Mapa from "@/screens/Mapa";

export const metadata: Metadata = { description: HOME.metaDescription, alternates: { canonical: "/" } };

// Portada pública: el mapa con los lugares calificados de Tijuana. ?q= viene de la búsqueda del header.
export default async function Home({ searchParams }: { searchParams: Promise<{ q?: string }> }) {
  const { q } = await searchParams;
  const query = typeof q === "string" ? q.slice(0, 80) : "";
  const [map, feed, me] = await Promise.all([
    publicApi<{ items: MapCafe[] }>("/v1/cafes/map?city=tijuana"),
    publicApi<Page<Checkin>>("/v1/feed?scope=city"),
    getViewer(),
  ]);

  return (
    <>
      <SiteHeader onMap query={query} />
      <Mapa key={query} cafes={map?.items ?? []} recent={feed?.items ?? []} viewer={toViewer(me)} initialQuery={query} />
    </>
  );
}
