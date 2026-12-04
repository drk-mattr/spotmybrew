import type { Metadata } from "next";
import { api, getToken } from "@/lib/api";
import type { TopResult } from "@/lib/types";
import { getLoc, locQuery } from "@/lib/location";
import { DEFAULT_AREA } from "@/lib/loc";
import { kindLabel, parseKind } from "@/lib/kinds";
import { getT } from "@/i18n/server";
import { Tabs, TopList } from "@/screens/Explorar";
import MiniMap from "@/components/MiniMap";
import Cerca from "./Cerca";

export async function generateMetadata(): Promise<Metadata> {
  const t = await getT();
  return { title: t("explore.bestNear"), description: t("explore.metaDescription") };
}

// Pública: el ranking y "Cerca de ti" se ven sin cuenta. Calificar y seguir piden entrar.
export default async function ExplorarPage({ searchParams }: { searchParams: Promise<{ tab?: string; kind?: string }> }) {
  const { tab: requested, kind: requestedKind } = await searchParams;
  const tab = requested === "cerca" ? "cerca" : "top";
  const kind = parseKind(requestedKind) ?? "coffee";
  // Sin lat/lng: el servidor no conoce tu ubicación. La distancia se agrega en el navegador si ya diste permiso.
  // Con tu ubicación aproximada (cookie), el ranking es de lo que hay a 25 km; sin ella, Tijuana.
  const loc = await getLoc();
  const t = await getT();
  const [top, token] = await Promise.all([tab === "top" ? api<TopResult>(`/v1/cafes/top?${locQuery(loc, { kind, ...(loc ? { radius_km: "25" } : {}) })}`) : null, getToken()]);
  const area = loc ? (top?.items.length ? (top.area_name ?? null) : null) : DEFAULT_AREA;

  return (
    <div className="wrap two-col explore-layout">
      {!top && (
        <Cerca key={kind} kind={kind} loggedIn={Boolean(token)}>
          <Tabs tab={tab} kind={kind} area={loc ? null : DEFAULT_AREA} />
        </Cerca>
      )}
      {top && (
        <main className="col-main">
          <Tabs tab={tab} kind={kind} area={area} />
          <div className="list">
            <TopList items={top.items} />
          </div>
        </main>
      )}
      {top && top.items.length > 0 && (
        <aside className="col-side">
          <div className="side-card sticky-map" aria-label={t("explore.mapLabel", { kind: kindLabel(t, kind) })}>
            <MiniMap points={top.items.slice(0, 20)} linkToPlace />
          </div>
        </aside>
      )}
    </div>
  );
}
