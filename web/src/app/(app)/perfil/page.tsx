import { redirect } from "next/navigation";
import { api } from "@/lib/api";
import type { Me } from "@/lib/types";

export default async function PerfilPage() {
  const me = await api<Me>("/v1/me");
  redirect(me.username ? `/u/${me.username}` : "/entrar");
}
