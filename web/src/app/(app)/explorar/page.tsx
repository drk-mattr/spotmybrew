import { api } from "@/lib/api";
import type { Cafe } from "@/lib/types";
import { parseKind } from "@/lib/kinds";
import { Tabs, TopList } from "@/screens/Explorar";
import Cerca from "./Cerca";

export default async function ExplorarPage({ searchParams }: { searchParams: Promise<{ tab?: string; kind?: string }> }) {
  const { tab: requested, kind: requestedKind } = await searchParams;
  const tab = requested === "cerca" ? "cerca" : "top";
  const kind = parseKind(requestedKind) ?? "coffee";
  // Sin lat/lng: el servidor no conoce tu ubicación. La distancia se agrega en el navegador si ya diste permiso.
  const top = tab === "top" ? await api<{ items: Cafe[] }>(`/v1/cafes/top?kind=${kind}`) : null;

  return (
    <main>
      <Tabs tab={tab} kind={kind} />
      <div className="list">{top ? <TopList items={top.items} /> : <Cerca kind={kind} />}</div>
    </main>
  );
}
