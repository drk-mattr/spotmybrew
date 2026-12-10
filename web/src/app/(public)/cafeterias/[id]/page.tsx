import type { Metadata } from "next";
import { permanentRedirect } from "next/navigation";
import { api, getToken, publicApi } from "@/lib/api";
import { cafeHref } from "@/lib/links";
import { kindLabel, kindOf } from "@/lib/kinds";
import { getT } from "@/i18n/server";
import { rating } from "@/lib/format";
import type { Cafe, Checkin, Drink, Page } from "@/lib/types";
import Cafeteria from "@/screens/Cafeteria";
import { getViewer } from "@/lib/viewer";

// /cafeterias/<slug>. El segmento se llama [id] por historia: también acepta el id numérico de los links
// viejos y los redirige (308) al slug, igual que ?checkin=<id> → ?checkin=<public_id>.

// Título y vista previa al compartir: "Praga Café · SpotMyBrew", con la calificación y la foto si hay.
export async function generateMetadata({ params }: { params: Promise<{ id: string }> }): Promise<Metadata> {
  const { id } = await params;
  const cafe = await publicApi<Cafe>(`/v1/cafes/${encodeURIComponent(id)}`);
  if (!cafe) return {};
  const t = await getT();
  const label = kindLabel(t, kindOf(cafe.kind));
  const where = cafe.city_name ? t("place.metaIn", { kind: label, city: cafe.city_name }) : label;
  const description = `${where} · ★ ${rating(cafe.rating_avg)} (${t("common.ratings", { count: cafe.checkins_count })})${cafe.address ? ` · ${cafe.address}` : ""}`;
  return {
    title: cafe.name,
    description,
    openGraph: { title: cafe.name, description, ...(cafe.photo_url ? { images: [cafe.photo_url] } : {}) },
  };
}

export default async function CafeteriaPage({ params, searchParams }: { params: Promise<{ id: string }>; searchParams: Promise<{ bebida?: string; checkin?: string; comentarios?: string }> }) {
  const { id } = await params;
  const { bebida, checkin, comentarios } = await searchParams;
  const ref = id;
  // Sin lat/lng: la distancia la calcula el navegador si ya diste permiso de ubicación.
  const [cafe, checkins, drinks, token, viewer] = await Promise.all([
    api<Cafe>(`/v1/cafes/${encodeURIComponent(ref)}`),
    api<Page<Checkin>>(`/v1/cafes/${encodeURIComponent(ref)}/checkins`),
    publicApi<{ items: Drink[] }>(`/v1/cafes/${encodeURIComponent(ref)}/drinks`),
    getToken(),
    getViewer(),
  ]);

  // La calificación resaltada: por public_id (o por id en links viejos).
  const wanted = typeof checkin === "string" && checkin ? checkin : undefined;
  let focused = wanted ? checkins.items.find((c) => c.public_id === wanted || String(c.id) === wanted) : undefined;
  if (wanted && !focused) focused = (await publicApi<Checkin>(`/v1/checkins/${encodeURIComponent(wanted)}`)) ?? undefined;

  // Link viejo con ids → la URL pública con slug y public_id.
  const canonicalCheckin = focused?.public_id ?? wanted;
  if (cafe.slug && (ref !== cafe.slug || (wanted && canonicalCheckin !== wanted))) {
    permanentRedirect(cafeHref(cafe, { bebida, checkin: canonicalCheckin, comentarios }));
  }

  return <Cafeteria cafe={cafe} checkins={checkins} drinks={drinks?.items ?? []} highlight={typeof bebida === "string" ? bebida : undefined} loggedIn={Boolean(token)} viewerId={viewer?.id} admin={Boolean(viewer?.admin)} openComments={comentarios === "1"} focus={focused?.id} />;
}
