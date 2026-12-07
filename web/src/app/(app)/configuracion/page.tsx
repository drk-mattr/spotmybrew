import type { Metadata } from "next";
import { api, publicApi } from "@/lib/api";
import { getT } from "@/i18n/server";
import type { Me, Settings } from "@/lib/types";
import SettingsScreen, { PUSH_KINDS } from "@/components/settings/SettingsScreen";

export async function generateMetadata(): Promise<Metadata> {
  return { title: (await getT())("settings.title"), robots: { index: false } };
}

// /configuracion (contrato v6 §7): idioma, notificaciones, privacidad (cuenta privada, comentarios, bloqueados — v10) y cuenta.
// Sin sesión, el layout de (app) manda a /entrar. Si el API todavía no tiene /me/settings, se arma con /me.
export default async function ConfiguracionPage() {
  const t = await getT();
  const [me, settings] = await Promise.all([api<Me>("/v1/me"), publicApi<Settings>("/v1/me/settings")]);
  const initial: Settings = {
    locale: settings?.locale ?? me.locale ?? t.locale,
    comments_enabled: settings?.comments_enabled ?? me.comments_enabled ?? false,
    push: Object.fromEntries(PUSH_KINDS.map((k) => [k, settings?.push?.[k] ?? true])),
  };

  return <SettingsScreen initial={initial} email={me.email} username={me.username} isPrivate={Boolean(me.private)} pendingRequests={me.pending_follow_requests ?? 0} />;
}
