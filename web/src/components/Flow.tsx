"use client";

import Link from "next/link";
import { useRouter } from "next/navigation";
import { createContext, useCallback, useContext, type ComponentProps } from "react";
import { useT } from "@/i18n/client";
import { Close } from "./Icons";

// El flujo de calificar vive en dos lugares:
// - modal (ruta interceptada en @modal): los pasos cambian con replace para que "atrás" cierre la modal;
// - página completa (carga directa o recarga de /calificar/...): navegación dura entre pasos, porque una
//   navegación suave a /calificar/... siempre se intercepta y abriría la modal encima de la página.
type Flow = { modal: boolean; close: () => void };

export const FlowContext = createContext<Flow>({ modal: false, close: () => {} });

export function useFlow() {
  return useContext(FlowContext);
}

// Ir a otro paso del flujo. `replace` (p. ej. al publicar) aplica a la página completa; en la modal
// siempre se reemplaza.
export function useFlowGo() {
  const { modal } = useFlow();
  const router = useRouter();
  return useCallback(
    (href: string, { replace = false } = {}) => {
      if (modal) router.replace(href, { scroll: false });
      else if (replace) window.location.replace(href);
      else window.location.assign(href);
    },
    [modal, router],
  );
}

export function FlowLink({ href, ...rest }: Omit<ComponentProps<"a">, "href"> & { href: string }) {
  const { modal } = useFlow();
  if (modal) return <Link href={href} replace scroll={false} {...rest} />;
  return <a href={href} {...rest} />;
}

// Botón de cerrar la modal. En página completa no se muestra (deja el hueco para centrar el título).
export function FlowClose({ className = "circle", placeholder = true }: { className?: string; placeholder?: boolean }) {
  const { modal, close } = useFlow();
  const t = useT();
  if (!modal) return placeholder ? <span className="spacer" /> : null;
  return (
    <button type="button" className={className} aria-label={t("common.close")} onClick={close}>
      <Close />
    </button>
  );
}
