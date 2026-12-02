"use client";

import { useEffect, useState } from "react";
import styles from "./Safety.module.css";

const EVENT = "smb:toast";
const KEY = "smb-toast";

// Muestra un aviso abajo. `afterReload`: lo guarda para mostrarlo en la siguiente carga completa.
export function toast(message: string, { afterReload = false } = {}) {
  if (afterReload) {
    try {
      sessionStorage.setItem(KEY, message);
    } catch {}
  }
  window.dispatchEvent(new CustomEvent(EVENT, { detail: message }));
}

export default function Toaster() {
  const [message, setMessage] = useState<string | null>(null);

  useEffect(() => {
    const show = (e: Event) => setMessage((e as CustomEvent<string>).detail);
    window.addEventListener(EVENT, show);
    try {
      const pending = sessionStorage.getItem(KEY);
      if (pending) {
        sessionStorage.removeItem(KEY);
        // Fuera del cuerpo del efecto: aviso que dejó una navegación completa (p. ej. al borrar la cuenta).
        queueMicrotask(() => setMessage(pending));
      }
    } catch {}
    return () => window.removeEventListener(EVENT, show);
  }, []);

  useEffect(() => {
    if (!message) return;
    try {
      sessionStorage.removeItem(KEY);
    } catch {}
    const t = setTimeout(() => setMessage(null), 4200);
    return () => clearTimeout(t);
  }, [message]);

  return message ? (
    <div className={styles.toast} role="status" aria-live="polite">
      {message}
    </div>
  ) : null;
}
