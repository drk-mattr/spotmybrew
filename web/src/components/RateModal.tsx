"use client";

import { usePathname, useRouter } from "next/navigation";
import { useCallback, useEffect, useMemo, useRef } from "react";
import { useT } from "@/i18n/client";
import { FlowContext } from "./Flow";

const reducedMotion = () => window.matchMedia("(prefers-reduced-motion: reduce)").matches;

// Calificar sin salir de la página: el flujo de /calificar abierto encima de donde estabas
// (ruta interceptada en el slot @modal del layout raíz). Cerrar = regresar en el historial,
// así la página de atrás queda igual (scroll, mapa, filtros).
export default function RateModal({ children }: { children: React.ReactNode }) {
  const pathname = usePathname();
  // Si el usuario sale del flujo desde la modal (p. ej. "Ver lugar"), el slot conserva su último
  // contenido hasta la siguiente carga; aquí lo ocultamos.
  if (!pathname.startsWith("/calificar")) return null;
  return <Dialog tone={pathname.startsWith("/calificar/listo") ? "accent" : "dark"} step={pathname}>{children}</Dialog>;
}

function Dialog({ children, tone, step }: { children: React.ReactNode; tone: "accent" | "dark"; step: string }) {
  const router = useRouter();
  const t = useT();
  const ref = useRef<HTMLDialogElement>(null);
  const card = useRef<HTMLDivElement>(null);
  const body = useRef<HTMLDivElement>(null);
  const closing = useRef(false);

  const close = useCallback(() => {
    if (closing.current) return;
    closing.current = true;
    const el = card.current;
    if (!el || reducedMotion()) return router.back();
    ref.current?.setAttribute("data-closing", "");
    setTimeout(() => router.back(), 180);
  }, [router]);

  // Abrir como modal nativa (foco atrapado, resto de la página inerte), bloquear el scroll de atrás
  // y devolver el foco a lo que lo tenía al cerrar.
  useEffect(() => {
    const dialog = ref.current!;
    closing.current = false;
    const prev = document.activeElement as HTMLElement | null;
    const root = document.documentElement;
    const gap = window.innerWidth - root.clientWidth;
    const saved = { overflow: root.style.overflow, paddingRight: document.body.style.paddingRight };
    root.style.overflow = "hidden";
    if (gap > 0) document.body.style.paddingRight = `${gap}px`;
    if (!dialog.open) dialog.showModal();
    return () => {
      closing.current = true; // ya se fue: nada de navegar otra vez si llega un "close" tardío
      if (dialog.open) dialog.close();
      root.style.overflow = saved.overflow;
      document.body.style.paddingRight = saved.paddingRight;
      if (prev?.isConnected) prev.focus({ preventScroll: true });
    };
  }, []);

  // Cada paso empieza arriba y con el foco en su primer control (el contenido anterior ya no existe).
  const first = useRef(true);
  useEffect(() => {
    if (first.current) {
      first.current = false;
      return;
    }
    body.current?.scrollTo({ top: 0 });
    body.current?.querySelector<HTMLElement>("a, button, input")?.focus({ preventScroll: true });
  }, [step]);

  // Deslizar hacia abajo desde la agarradera (móvil).
  const drag = useRef<{ y: number; dy: number } | null>(null);
  const onPointerDown = (e: React.PointerEvent) => {
    e.currentTarget.setPointerCapture(e.pointerId);
    drag.current = { y: e.clientY, dy: 0 };
    card.current!.style.transition = "none";
  };
  const onPointerMove = (e: React.PointerEvent) => {
    if (!drag.current) return;
    drag.current.dy = Math.max(0, e.clientY - drag.current.y);
    card.current!.style.transform = `translateY(${drag.current.dy}px)`;
  };
  const onPointerUp = () => {
    const d = drag.current;
    drag.current = null;
    const el = card.current!;
    el.style.transition = "";
    if (d && d.dy > 110) {
      el.style.transform = "translateY(100%)";
      close();
    } else el.style.transform = "";
  };

  const flow = useMemo(() => ({ modal: true, close }), [close]);

  return (
    <dialog
      ref={ref}
      className="rate-modal"
      aria-modal="true"
      aria-label={t("rate.modalLabel")}
      // Esc (o el gesto de atrás en Android) llega como "cancel": cerramos navegando hacia atrás.
      onCancel={(e) => {
        e.preventDefault();
        close();
      }}
      // Si el navegador la cerró por su cuenta, sincronizamos la URL.
      onClose={() => !ref.current?.open && close()}
      onClick={(e) => e.target === e.currentTarget && close()}
      // Soltar una foto fuera del área de la foto no debe abrirla en el navegador.
      onDragOver={(e) => e.dataTransfer.types.includes("Files") && e.preventDefault()}
      onDrop={(e) => e.preventDefault()}
    >
      <div ref={card} className="rate-modal-card" data-tone={tone}>
        <div className="rate-modal-handle" aria-hidden="true" onPointerDown={onPointerDown} onPointerMove={onPointerMove} onPointerUp={onPointerUp} onPointerCancel={onPointerUp}>
          <span />
        </div>
        <div ref={body} className="rate-modal-body">
          <FlowContext.Provider value={flow}>{children}</FlowContext.Provider>
        </div>
      </div>
    </dialog>
  );
}
