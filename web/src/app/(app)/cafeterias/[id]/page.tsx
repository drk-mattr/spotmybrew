import { api } from "@/lib/api";
import type { Cafe, Checkin, Page } from "@/lib/types";
import Cafeteria from "@/screens/Cafeteria";

export default async function CafeteriaPage({ params }: { params: Promise<{ id: string }> }) {
  const { id } = await params;
  // Sin lat/lng: la distancia la calcula el navegador si ya diste permiso de ubicación.
  const [cafe, checkins] = await Promise.all([
    api<Cafe>(`/v1/cafes/${encodeURIComponent(id)}`),
    api<Page<Checkin>>(`/v1/cafes/${encodeURIComponent(id)}/checkins`),
  ]);

  return <Cafeteria cafe={cafe} checkins={checkins} />;
}
