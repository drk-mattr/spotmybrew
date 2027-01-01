import "server-only";
import { cache } from "react";
import { getToken, publicApi } from "@/lib/api";
import type { Me } from "@/lib/types";

// Usuario con sesión (o null). Se pide una vez por request aunque lo usen el header y la página.
export const getViewer = cache(async (): Promise<Me | null> => {
  if (!(await getToken())) return null;
  return publicApi<Me>("/v1/me");
});

// Lo mínimo para pintar el avatar en componentes de cliente (nunca el email).
export type Viewer = {
  id: number;
  username: string | null;
  display_name: string | null;
  avatar_url?: string;
  unread: number;
  // Conversaciones con mensajes sin leer en la bandeja (contrato v7).
  unreadMessages: number;
  admin?: boolean;
  superadmin?: boolean;
  // Contrato v8: link para invitar amigos y cuántos se unieron con él.
  inviteUrl: string | null;
  invitedCount: number;
};
export const toViewer = (me: Me | null): Viewer | null =>
  me
    ? {
        id: me.id,
        username: me.username,
        display_name: me.display_name,
        avatar_url: me.avatar_url,
        unread: me.unread_notifications ?? 0,
        unreadMessages: me.unread_messages ?? 0,
        admin: Boolean(me.admin),
        superadmin: Boolean(me.superadmin),
        inviteUrl: me.invite_url ?? (me.username && !me.needs_username ? `https://spotmybrew.com/i/${me.username}` : null),
        invitedCount: me.invited_count ?? 0,
      }
    : null;
