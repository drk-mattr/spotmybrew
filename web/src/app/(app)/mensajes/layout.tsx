import type { Metadata } from "next";
import { redirect } from "next/navigation";
import { getT } from "@/i18n/server";
import { getViewer } from "@/lib/viewer";
import ChatShell from "@/components/chat/ChatShell";

export async function generateMetadata(): Promise<Metadata> {
  return { title: (await getT())("chat.title"), robots: { index: false } };
}

// /mensajes: lista de conversaciones + chat abierto (contrato v7 §4 Web). Solo con sesión.
export default async function MensajesLayout({ children }: { children: React.ReactNode }) {
  const me = await getViewer();
  if (!me) redirect("/entrar?next=/mensajes");
  return <ChatShell me={{ id: me.id, username: me.username, display_name: me.display_name, avatar_url: me.avatar_url ?? null }}>{children}</ChatShell>;
}
