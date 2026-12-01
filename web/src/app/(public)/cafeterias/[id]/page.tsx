import type { Metadata } from "next";
import { api, getToken, publicApi } from "@/lib/api";
import { KIND, kindOf } from "@/lib/kinds";
import { rating } from "@/lib/format";
import type { Cafe, Checkin, Page } from "@/lib/types";
import Cafeteria from "@/screens/Cafeteria";

// Título y vista previa al compartir: "Praga Café · SpotMyBrew", con la calificación y la foto si hay.
export async function generateMetadata({ params }: { params: Promise<{ id: string }> }): Promise<Metadata> {
  const { id } = await params;
  const cafe = await publicApi<Cafe>(`/v1/cafes/${encodeURIComponent(id)}`);
  if (!cafe) return {};
  const description = `${KIND[kindOf(cafe.kind)].label} en Tijuana · ★ ${rating(cafe.rating_avg)} (${cafe.checkins_count} calificaciones)${cafe.address ? ` · ${cafe.address}` : ""}`;
  return {
    title: cafe.name,
    description,
    openGraph: { title: cafe.name, description, ...(cafe.photo_url ? { images: [cafe.photo_url] } : {}) },
  };
}

export default async function CafeteriaPage({ params }: { params: Promise<{ id: string }> }) {
  const { id } = await params;
  // Sin lat/lng: la distancia la calcula el navegador si ya diste permiso de ubicación.
  const [cafe, checkins, token] = await Promise.all([
    api<Cafe>(`/v1/cafes/${encodeURIComponent(id)}`),
    api<Page<Checkin>>(`/v1/cafes/${encodeURIComponent(id)}/checkins`),
    getToken(),
  ]);

  return <Cafeteria cafe={cafe} checkins={checkins} loggedIn={Boolean(token)} />;
}
