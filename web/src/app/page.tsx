import type { Metadata } from "next";
import { getToken, publicApi } from "@/lib/api";
import { HOME } from "@/lib/copy";
import type { Checkin, MapCafe, Me, Page } from "@/lib/types";
import Mapa from "@/screens/Mapa";

export const metadata: Metadata = { title: HOME.metaTitle, description: HOME.metaDescription };

// Portada pública: el mapa con los lugares calificados de Tijuana. Con sesión, el botón lleva a /inicio.
export default async function Home() {
  const token = await getToken();
  const [map, feed, me] = await Promise.all([
    publicApi<{ items: MapCafe[] }>("/v1/cafes/map?city=tijuana"),
    publicApi<Page<Checkin>>("/v1/feed?scope=city"),
    token ? publicApi<Me>("/v1/me") : null,
  ]);
  // Solo lo que pinta el avatar: el email no viaja al HTML.
  const viewer = me ? { id: me.id, username: me.username, display_name: me.display_name, avatar_url: me.avatar_url } : null;

  return <Mapa cafes={map?.items ?? []} recent={feed?.items ?? []} viewer={viewer} />;
}
