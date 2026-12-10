"use client";

import { useRouter } from "next/navigation";
import { useState } from "react";
import { useT } from "@/i18n/client";
import { clientApi } from "@/lib/client";
import type { Conversation } from "@/lib/chat/types";
import { toast } from "../safety/Toaster";

// "Mensaje" en el perfil de alguien más: abre (o crea) la conversación directa con esa persona.
export default function MessageButton({ username }: { username: string }) {
  const router = useRouter();
  const t = useT();
  const [busy, setBusy] = useState(false);

  async function open() {
    setBusy(true);
    try {
      const res = await clientApi<Conversation | { conversation: Conversation }>("/conversations", { method: "POST", body: JSON.stringify({ usernames: [username] }) });
      const conv = "conversation" in res && res.conversation ? res.conversation : (res as Conversation);
      router.push(`/mensajes/${conv.id}`);
    } catch (e) {
      toast(e instanceof Error && e.message ? e.message : t("common.failed"));
      setBusy(false);
    }
  }

  return (
    <button type="button" className="pill" disabled={busy} onClick={open}>
      {t("profile.message")}
    </button>
  );
}
