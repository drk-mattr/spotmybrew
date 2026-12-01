import { api } from "@/lib/api";
import type { Cafe } from "@/lib/types";
import { Tabs, TopList } from "@/screens/Explorar";
import Cerca from "./Cerca";

export default async function ExplorarPage({ searchParams }: { searchParams: Promise<{ tab?: string }> }) {
  const { tab: requested } = await searchParams;
  const tab = requested === "cerca" ? "cerca" : "top";
  // Sin lat/lng: el servidor no conoce tu ubicación. La distancia se agrega en el navegador si ya diste permiso.
  const top = tab === "top" ? await api<{ items: Cafe[] }>("/v1/cafes/top") : null;

  return (
    <main>
      <Tabs tab={tab} />
      <div className="list">{top ? <TopList items={top.items} /> : <Cerca />}</div>
    </main>
  );
}
