import { redirect } from "next/navigation";
import { getToken } from "@/lib/api";
import { loginHref } from "@/lib/links";
import { getViewer } from "@/lib/viewer";
import RateModal from "@/components/RateModal";

// /calificar interceptado: con navegación dentro del sitio el flujo se abre en una modal encima de la
// página actual. Al recargar o abrir el link directo, se ve la página completa (app/calificar).
export default async function CalificarModalLayout({ children }: { children: React.ReactNode }) {
  if (!(await getToken())) redirect(loginHref("/calificar"));
  const viewer = await getViewer();
  if (viewer && !viewer.username) redirect(loginHref("/calificar"));
  return <RateModal>{children}</RateModal>;
}
