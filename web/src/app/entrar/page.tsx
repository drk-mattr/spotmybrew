import { cookies } from "next/headers";
import { safeNext } from "@/lib/api";
import { REF_COOKIE, validRef } from "@/lib/invite";
import Entrar from "@/screens/Entrar";

// ?next=/ruta para regresar después de entrar (p. ej. desde "Calificar aquí" o "Seguir").
// Si llegó por un link de invitación (cookie smb_ref), se muestra "Te invitó @x" (contrato v8).
export default async function EntrarPage({ searchParams }: { searchParams: Promise<{ next?: string | string[] }> }) {
  const { next } = await searchParams;
  const ref = (await cookies()).get(REF_COOKIE)?.value;
  return <Entrar next={safeNext(next) ?? undefined} invitedBy={validRef(ref) ? ref : undefined} />;
}
