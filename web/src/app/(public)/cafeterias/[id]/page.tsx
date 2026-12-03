import type { Metadata } from "next";
import { api, getToken, publicApi } from "@/lib/api";
import { KIND, kindOf } from "@/lib/kinds";
import { rating } from "@/lib/format";
import type { Cafe, Checkin, Drink, Page } from "@/lib/types";
import Cafeteria from "@/screens/Cafeteria";
import { getViewer } from "@/lib/viewer";

// Título y vista previa al compartir: "Praga Café · SpotMyBrew", con la calificación y la foto si hay.
export async function generateMetadata({ params }: { params: Promise<{ id: string }> }): Promise<Metadata> {
  const { id } = await params;
  const cafe = await publicApi<Cafe>(`/v1/cafes/${encodeURIComponent(id)}`);
  if (!cafe) return {};
  const description = `${KIND[kindOf(cafe.kind)].label}${cafe.city_name ? ` en ${cafe.city_name}` : ""} · ★ ${rating(cafe.rating_avg)} (${cafe.checkins_count} calificaciones)${cafe.address ? ` · ${cafe.address}` : ""}`;
  return {
    title: cafe.name,
    description,
    openGraph: { title: cafe.name, description, ...(cafe.photo_url ? { images: [cafe.photo_url] } : {}) },
  };
}

export default async function CafeteriaPage({ params, searchParams }: { params: Promise<{ id: string }>; searchParams: Promise<{ bebida?: string; checkin?: string }> }) {
  const { id } = await params;
  const { bebida, checkin } = await searchParams;
  // Sin lat/lng: la distancia la calcula el navegador si ya diste permiso de ubicación.
  const [cafe, checkins, drinks, token, viewer] = await Promise.all([
    api<Cafe>(`/v1/cafes/${encodeURIComponent(id)}`),
    api<Page<Checkin>>(`/v1/cafes/${encodeURIComponent(id)}/checkins`),
    publicApi<{ items: Drink[] }>(`/v1/cafes/${encodeURIComponent(id)}/drinks`),
    getToken(),
    getViewer(),
  ]);

  return <Cafeteria cafe={cafe} checkins={checkins} drinks={drinks?.items ?? []} highlight={typeof bebida === "string" ? bebida : undefined} loggedIn={Boolean(token)} viewerId={viewer?.id} admin={Boolean(viewer?.admin)} focus={typeof checkin === "string" && /^\d+$/.test(checkin) ? Number(checkin) : undefined} />;
}
