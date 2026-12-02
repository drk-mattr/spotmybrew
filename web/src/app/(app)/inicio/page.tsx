import { api, publicApi } from "@/lib/api";
import { getLoc, locQuery } from "@/lib/location";
import { DEFAULT_AREA } from "@/lib/loc";
import type { Checkin, MapCafe, Me, Page, TopResult } from "@/lib/types";
import { toMapCafe } from "@/lib/cafes";
import Inicio, { type FeedTab } from "@/screens/Inicio";

export default async function InicioPage({ searchParams }: { searchParams: Promise<{ tab?: string; before?: string }> }) {
  const { tab: requested, before } = await searchParams;
  const me = await api<Me>("/v1/me");
  // Si todavía no sigues a nadie, el feed abre en "Cerca" para que nunca se vea vacío. ?tab=tijuana es el nombre viejo.
  const tab: FeedTab = requested === "amigos" ? "amigos" : requested === "cerca" || requested === "tijuana" ? "cerca" : me.following_count > 0 ? "amigos" : "cerca";
  const loc = await getLoc();
  // "Cerca": check-ins a 50 km de tu ubicación; sin ubicación, los de Tijuana como antes.
  const qs =
    tab === "amigos"
      ? new URLSearchParams({ scope: "friends", ...(before ? { before } : {}) }).toString()
      : loc
        ? locQuery(loc, { scope: "nearby", radius_km: "50", ...(before ? { before } : {}) })
        : new URLSearchParams({ scope: "city", ...(before ? { before } : {}) }).toString();
  const [feed, top] = await Promise.all([
    api<Page<Checkin>>(`/v1/feed?${qs}`),
    loc ? publicApi<TopResult>(`/v1/cafes/top?${locQuery(loc, { radius_km: "25" })}`) : publicApi<{ items: MapCafe[] }>("/v1/cafes/map?city=tijuana"),
  ]);
  const items: MapCafe[] = (top?.items ?? []).slice(0, 6).map(toMapCafe);
  // area_name sin resultados es la ciudad más cercana (puede estar lejísimos): entonces "cerca de ti".
  const area = loc ? (items.length ? ((top as TopResult | null)?.area_name ?? null) : null) : DEFAULT_AREA;

  return <Inicio me={me} tab={tab} feed={feed} top={items} area={area} />;
}
