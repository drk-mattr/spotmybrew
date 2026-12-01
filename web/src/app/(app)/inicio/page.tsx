import { api, publicApi } from "@/lib/api";
import type { Checkin, MapCafe, Me, Page } from "@/lib/types";
import Inicio, { type FeedTab } from "@/screens/Inicio";

export default async function InicioPage({ searchParams }: { searchParams: Promise<{ tab?: string; before?: string }> }) {
  const { tab: requested, before } = await searchParams;
  const me = await api<Me>("/v1/me");
  // Si todavía no sigues a nadie, el feed abre en Tijuana para que nunca se vea vacío.
  const tab: FeedTab = requested === "amigos" || requested === "tijuana" ? requested : me.following_count > 0 ? "amigos" : "tijuana";
  const scope = tab === "amigos" ? "friends" : "city";
  const qs = new URLSearchParams({ scope, ...(before ? { before } : {}) });
  const [feed, map] = await Promise.all([api<Page<Checkin>>(`/v1/feed?${qs}`), publicApi<{ items: MapCafe[] }>("/v1/cafes/map?city=tijuana")]);

  return <Inicio me={me} tab={tab} feed={feed} top={(map?.items ?? []).slice(0, 6)} />;
}
