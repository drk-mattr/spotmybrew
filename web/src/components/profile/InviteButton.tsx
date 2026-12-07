"use client";

import { useT } from "@/i18n/client";
import type { T } from "@/i18n/translate";
import { toast } from "../safety/Toaster";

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
  return (
    <button type="button" className="pill" onClick={() => shareInvite(url, t)}>
      {t("profile.invite")}
    </button>
  );
}
