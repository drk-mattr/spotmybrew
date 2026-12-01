import type { Metadata } from "next";
import { api, getToken } from "@/lib/api";
import type { Cafe } from "@/lib/types";
import { KIND, parseKind } from "@/lib/kinds";
import { Tabs, TopList } from "@/screens/Explorar";
import MiniMap from "@/components/MiniMap";
import Cerca from "./Cerca";

export const metadata: Metadata = { title: "Lo mejor de Tijuana", description: "El ranking de cafés y cervecerías de Tijuana según la gente que los visita." };

// Pública: el ranking y "Cerca de ti" se ven sin cuenta. Calificar y seguir piden entrar.
export default async function ExplorarPage({ searchParams }: { searchParams: Promise<{ tab?: string; kind?: string }> }) {
  const { tab: requested, kind: requestedKind } = await searchParams;
  const tab = requested === "cerca" ? "cerca" : "top";
  const kind = parseKind(requestedKind) ?? "coffee";
  // Sin lat/lng: el servidor no conoce tu ubicación. La distancia se agrega en el navegador si ya diste permiso.
  const [top, token] = await Promise.all([tab === "top" ? api<{ items: Cafe[] }>(`/v1/cafes/top?kind=${kind}`) : null, getToken()]);

  return (
    <div className="wrap two-col explore-layout">
      <main className="col-main">
        <Tabs tab={tab} kind={kind} />
        <div className="list">{top ? <TopList items={top.items} /> : <Cerca kind={kind} loggedIn={Boolean(token)} />}</div>
      </main>
      {top && top.items.length > 0 && (
        <aside className="col-side">
          <div className="side-card sticky-map" aria-label={`Mapa del top de ${KIND[kind].label}`}>
            <MiniMap points={top.items.slice(0, 20)} linkToPlace />
          </div>
        </aside>
      )}
    </div>
  );
}
