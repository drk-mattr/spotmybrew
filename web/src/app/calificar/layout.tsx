import { redirect } from "next/navigation";
import { getToken } from "@/lib/api";
import { getViewer } from "@/lib/viewer";
import SiteHeader from "@/components/SiteHeader";

// En escritorio el flujo va en una tarjeta centrada bajo el header; en móvil, a pantalla completa.
export default async function CalificarLayout({ children }: { children: React.ReactNode }) {
  if (!(await getToken())) redirect("/entrar?next=/calificar");
  const viewer = await getViewer();
  if (viewer && !viewer.username) redirect("/entrar?next=/calificar");
  return (
    <div className="flow-page">
      <SiteHeader />
      <div className="flow-stage">{children}</div>
    </div>
  );
}
