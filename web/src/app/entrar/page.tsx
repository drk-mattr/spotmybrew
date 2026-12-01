import { safeNext } from "@/lib/api";
import Entrar from "@/screens/Entrar";

// ?next=/ruta para regresar después de entrar (p. ej. desde "Calificar aquí" o "Seguir").
export default async function EntrarPage({ searchParams }: { searchParams: Promise<{ next?: string | string[] }> }) {
  const { next } = await searchParams;
  return <Entrar next={safeNext(next) ?? undefined} />;
}
