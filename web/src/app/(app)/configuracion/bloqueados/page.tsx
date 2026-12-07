import type { Metadata } from "next";
import { publicApi } from "@/lib/api";
import { getT } from "@/i18n/server";
import type { BlocksPage } from "@/lib/types";
import BlockedList from "@/components/settings/BlockedList";

export async function generateMetadata(): Promise<Metadata> {
  return { title: (await getT())("settings.blockedTitle"), robots: { index: false } };
}

// /configuracion/bloqueados (contrato v10): a quién bloqueaste, con Desbloquear. Sin sesión, el layout manda a /entrar.
// Si el API todavía no tiene /me/blocks, sale vacía.
export default async function BloqueadosPage() {
  const page = await publicApi<BlocksPage>("/v1/me/blocks");
  return <BlockedList initial={page ?? { items: [], next_before: null }} />;
}
