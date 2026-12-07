import type { Metadata } from "next";
import { publicApi } from "@/lib/api";
import { getT } from "@/i18n/server";
import type { FollowRequestsPage } from "@/lib/types";
import FollowRequests from "@/components/FollowRequests";

export async function generateMetadata(): Promise<Metadata> {
  return { title: (await getT())("notif.requestsTitle"), robots: { index: false } };
}

// /notificaciones/solicitudes (contrato v10): quién quiere seguir tu cuenta privada, con Aceptar / Rechazar.
// Si el API todavía no tiene /me/follow_requests, sale vacía.
export default async function SolicitudesPage() {
  const page = await publicApi<FollowRequestsPage>("/v1/me/follow_requests");
  return <FollowRequests initial={page ?? { items: [], next_before: null }} />;
}
