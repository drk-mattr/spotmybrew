import { api, ApiError, publicApi } from "@/lib/api";
import { getLoc, locQuery } from "@/lib/location";
import { DEFAULT_AREA } from "@/lib/loc";
import type { FeedPage, MapCafe, Me, TopResult } from "@/lib/types";
import { toMapCafe } from "@/lib/cafes";
import Inicio from "@/screens/Inicio";

// Inicio = un solo feed "Para ti" (contrato v6 §5): lo tuyo, la gente que sigues, sus reposts y lo que pasa a ≤ 50 km.
// La primera página se pinta aquí; las siguientes las pide el cliente con `cursor`.
export default async function InicioPage() {
  const me = await api<Me>("/v1/me");
  const loc = await getLoc();
  const query = locQuery(loc, { scope: "for_you" });
  const [feed, top] = await Promise.all([
    api<FeedPage>(`/v1/feed?${query}`).catch((e) => {
      // API anterior a v6: sin "for_you" cae en "Cerca" (o la ciudad) como antes.
      if (e instanceof ApiError && e.status >= 400 && e.status < 500) {
        return api<FeedPage>(`/v1/feed?${loc ? locQuery(loc, { scope: "nearby", radius_km: "50" }) : "scope=city"}`);
      }
      throw e;
    }),
    loc ? publicApi<TopResult>(`/v1/cafes/top?${locQuery(loc, { radius_km: "25" })}`) : publicApi<{ items: MapCafe[] }>("/v1/cafes/map?city=tijuana"),
  ]);
  const items: MapCafe[] = (top?.items ?? []).slice(0, 6).map(toMapCafe);
  // area_name sin resultados es la ciudad más cercana (puede estar lejísimos): entonces "cerca de ti".
  const area = loc ? (items.length ? ((top as TopResult | null)?.area_name ?? null) : null) : DEFAULT_AREA;

  return <Inicio me={me} feed={feed} query={query} top={items} area={area} />;
}
