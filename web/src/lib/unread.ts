"use client";

// Contador de notificaciones sin leer compartido por todas las campanas de la página (header de escritorio,
// encabezado del mapa en móvil) y /notificaciones. Un solo polling aunque haya varias campanas montadas:
// cada 60 s mientras la pestaña está visible y al volver a ella.
const POLL_MS = 60_000;

let count: number | null = null;
const listeners = new Set<() => void>();
let timer: ReturnType<typeof setInterval> | null = null;
let inflight = false;

function emit() {
  listeners.forEach((l) => l());
}

export function setUnread(n: number) {
  if (n === count) return;
  count = n;
  emit();
}

export function getUnread() {
  return count;
}

export async function refreshUnread() {
  if (inflight || document.visibilityState !== "visible") return;
  inflight = true;
  try {
    const res = await fetch("/api/v1/notifications/unread_count", { headers: { Accept: "application/json" }, cache: "no-store" });
    if (res.ok) setUnread(((await res.json()) as { unread_count: number }).unread_count);
  } catch {
    // Sin red: se queda el último valor.
  } finally {
    inflight = false;
  }
}

function onVisible() {
  if (document.visibilityState === "visible") refreshUnread();
}

function start() {
  timer = setInterval(refreshUnread, POLL_MS);
  document.addEventListener("visibilitychange", onVisible);
  window.addEventListener("focus", onVisible);
}

function stop() {
  if (timer) clearInterval(timer);
  timer = null;
  document.removeEventListener("visibilitychange", onVisible);
  window.removeEventListener("focus", onVisible);
}

export function subscribeUnread(listener: () => void) {
  listeners.add(listener);
  if (listeners.size === 1) start();
  return () => {
    listeners.delete(listener);
    if (listeners.size === 0) stop();
  };
}

// Marca como leídas esas ids (o todas sin ids) y actualiza el contador con lo que diga el API.
export async function markRead(ids?: number[]) {
  if (ids && ids.length === 0) return;
  const res = await fetch("/api/v1/notifications/read", {
    method: "POST",
    headers: { Accept: "application/json", "Content-Type": "application/json" },
    body: JSON.stringify(ids ? { ids } : {}),
  });
  if (res.ok) setUnread(((await res.json()) as { unread_count: number }).unread_count);
}
