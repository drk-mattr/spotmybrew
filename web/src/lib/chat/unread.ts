"use client";

import type { UnreadCounts } from "./types";

// Conversaciones con mensajes sin leer (bandeja y desconocidos), compartido por el ícono del header y
// /mensajes. Polling cada 60 s con la pestaña visible; en /mensajes lo actualizan además los eventos del socket.
const POLL_MS = 60_000;

let counts: UnreadCounts | null = null;
const listeners = new Set<() => void>();
let timer: ReturnType<typeof setInterval> | null = null;
let inflight = false;

export function setUnreadMessages(next: Partial<UnreadCounts>) {
  const merged = { inbox: 0, strangers: 0, ...counts, ...next };
  if (counts && merged.inbox === counts.inbox && merged.strangers === counts.strangers) return;
  counts = merged;
  listeners.forEach((l) => l());
}

export const getUnreadMessages = () => counts;

export async function refreshUnreadMessages() {
  if (inflight || document.visibilityState !== "visible") return;
  inflight = true;
  try {
    const res = await fetch("/api/v1/conversations/unread_count", { headers: { Accept: "application/json" }, cache: "no-store" });
    if (res.ok) {
      const body = (await res.json()) as Partial<UnreadCounts>;
      setUnreadMessages({ inbox: Number(body.inbox ?? 0), strangers: Number(body.strangers ?? 0) });
    }
  } catch {
    // Sin red: se queda el último valor.
  } finally {
    inflight = false;
  }
}

function onVisible() {
  if (document.visibilityState === "visible") refreshUnreadMessages();
}

export function subscribeUnreadMessages(listener: () => void) {
  listeners.add(listener);
  if (listeners.size === 1) {
    timer = setInterval(refreshUnreadMessages, POLL_MS);
    document.addEventListener("visibilitychange", onVisible);
    window.addEventListener("focus", onVisible);
  }
  return () => {
    listeners.delete(listener);
    if (listeners.size === 0) {
      if (timer) clearInterval(timer);
      timer = null;
      document.removeEventListener("visibilitychange", onVisible);
      window.removeEventListener("focus", onVisible);
    }
  };
}
