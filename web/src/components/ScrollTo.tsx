"use client";

import { useEffect } from "react";

// Lleva la vista a un elemento al abrir la página (p. ej. el check-in de una notificación).
export default function ScrollTo({ id }: { id: string }) {
  useEffect(() => {
    const el = document.getElementById(id);
    if (!el) return;
    const t = setTimeout(() => el.scrollIntoView({ block: "center", behavior: "smooth" }), 150);
    return () => clearTimeout(t);
  }, [id]);
  return null;
}
