"use client";

import { useT } from "@/i18n/client";
import type { T } from "@/i18n/translate";
import { toast } from "../safety/Toaster";
import { useShortUrl } from "@/lib/shortLinks";

// "Invitar amigos" (contrato v8): hoja de compartir del sistema si existe; si no, copia el link.
export async function shareInvite(url: string, t: T) {
  if (navigator.share) {
    try {
      await navigator.share({ title: "SpotMyBrew", text: t("invite.shareText"), url });
      return;
    } catch (e) {
      if (e instanceof DOMException && e.name === "AbortError") return;
    }
  }
  try {
    await navigator.clipboard.writeText(url);
    toast(t("invite.copied"));
  } catch {
    window.prompt(t("invite.copyPrompt"), url);
  }
}

// Píldora "Invitar" en tu perfil, junto a "Editar perfil".
export default function InviteButton({ url }: { url: string }) {
  const t = useT();
  // Link corto (cuenta los clics) a la misma invitación /i/<username>; mientras llega, el link completo.
  const short = useShortUrl(new URL(url).pathname);
  return (
    <button type="button" className="pill" onClick={() => shareInvite(short ?? url, t)}>
      {t("profile.invite")}
    </button>
  );
}
