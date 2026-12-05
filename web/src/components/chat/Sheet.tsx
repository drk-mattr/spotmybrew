"use client";

import { useEffect, useRef } from "react";
import { useT } from "@/i18n/client";
import { Close } from "../Icons";
import safety from "../safety/Safety.module.css";
import s from "./Chat.module.css";

// Hoja/diálogo nativo (abajo en móvil, al centro en escritorio). Se abre al montarse; cerrar = onClose.
export default function Sheet({ title, onClose, children, className = "" }: { title: string; onClose: () => void; children: React.ReactNode; className?: string }) {
  const t = useT();
  const ref = useRef<HTMLDialogElement>(null);
  const closeRef = useRef(onClose);
  useEffect(() => {
    closeRef.current = onClose;
  });

  useEffect(() => {
    const d = ref.current!;
    if (!d.open) d.showModal();
    // showModal enfoca el primer control (cerrar); si el contenido pide foco, se lo damos.
    d.querySelector<HTMLElement>("[data-autofocus]")?.focus();
    return () => {
      if (d.open) d.close();
    };
  }, []);

  return (
    <dialog
      ref={ref}
      className={`sheet ${safety.dialog} ${s.sheet} ${className}`}
      aria-label={title}
      onCancel={(e) => {
        e.preventDefault();
        closeRef.current();
      }}
      onClick={(e) => e.target === e.currentTarget && closeRef.current()}
    >
      <div className={s.sheetHead}>
        <h2 className={s.sheetTitle}>{title}</h2>
        <button type="button" className={s.iconBtn} aria-label={t("common.close")} onClick={() => closeRef.current()}>
          <Close size={18} />
        </button>
      </div>
      {children}
    </dialog>
  );
}
