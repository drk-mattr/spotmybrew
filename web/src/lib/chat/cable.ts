"use client";

import type { CableEvent } from "./types";

// Cliente mínimo del protocolo de Action Cable sobre WebSocket nativo (sin dependencias).
// Un solo socket por pestaña, abierto mientras haya alguien escuchando (la pantalla de mensajes).
// Reconecta con espera creciente; si no se puede (o el API no tiene /cable todavía), `status` queda en
// "offline" y las pantallas usan polling como respaldo.

export type CableStatus = "idle" | "connecting" | "open" | "offline";

const IDENTIFIER = JSON.stringify({ channel: "UserChannel" });
const STALE_MS = 12_000; // Action Cable manda ping cada 3 s
const MAX_BACKOFF = 30_000;

let ws: WebSocket | null = null;
let status: CableStatus = "idle";
let attempts = 0;
let retryTimer: ReturnType<typeof setTimeout> | null = null;
let staleTimer: ReturnType<typeof setInterval> | null = null;
let lastSeen = 0;
let stopped = true;
let opening = false;
const eventListeners = new Set<(e: CableEvent) => void>();
const statusListeners = new Set<() => void>();

function setStatus(s: CableStatus) {
  if (s === status) return;
  status = s;
  statusListeners.forEach((l) => l());
}

export const getCableStatus = () => status;
export function subscribeCableStatus(l: () => void) {
  statusListeners.add(l);
  return () => {
    statusListeners.delete(l);
  };
}

async function socketUrl(): Promise<string | null> {
  try {
    const res = await fetch("/api/cable", { headers: { Accept: "application/json" }, cache: "no-store", credentials: "same-origin" });
    if (!res.ok) return null;
    return ((await res.json()) as { url?: string }).url ?? null;
  } catch {
    return null;
  }
}

function scheduleRetry() {
  if (stopped) return;
  setStatus("offline");
  const wait = Math.min(MAX_BACKOFF, 1000 * 2 ** Math.min(attempts, 5)) * (0.75 + Math.random() * 0.5);
  attempts++;
  retryTimer = setTimeout(connect, wait);
}

function cleanup() {
  if (staleTimer) clearInterval(staleTimer);
  staleTimer = null;
  if (ws) {
    ws.onopen = ws.onmessage = ws.onclose = ws.onerror = null;
    try {
      ws.close();
    } catch {}
  }
  ws = null;
}

async function connect() {
  retryTimer = null;
  if (stopped || ws || opening) return;
  setStatus("connecting");
  opening = true;
  const url = await socketUrl();
  opening = false;
  if (stopped || ws) return;
  if (!url) return scheduleRetry();
  let socket: WebSocket;
  try {
    socket = new WebSocket(url, ["actioncable-v1-json", "actioncable-unsupported"]);
  } catch {
    return scheduleRetry();
  }
  ws = socket;
  lastSeen = Date.now();

  socket.onopen = () => {
    lastSeen = Date.now();
  };
  socket.onmessage = (ev) => {
    lastSeen = Date.now();
    let data: { type?: string; identifier?: string; message?: unknown; reconnect?: boolean };
    try {
      data = JSON.parse(ev.data as string);
    } catch {
      return;
    }
    switch (data.type) {
      case "welcome":
        socket.send(JSON.stringify({ command: "subscribe", identifier: IDENTIFIER }));
        return;
      case "ping":
        return;
      case "confirm_subscription":
        attempts = 0;
        setStatus("open");
        return;
      case "reject_subscription":
        cleanup();
        return scheduleRetry();
      case "disconnect":
        cleanup();
        // unauthorized (sin reconexión): se reintenta con calma por si fue un despliegue del API.
        if (data.reconnect === false) attempts = Math.max(attempts, 5);
        return scheduleRetry();
    }
    if (data.identifier === IDENTIFIER && data.message && typeof data.message === "object") {
      const event = data.message as CableEvent;
      eventListeners.forEach((l) => l(event));
    }
  };
  socket.onclose = () => {
    if (ws !== socket) return;
    cleanup();
    scheduleRetry();
  };
  socket.onerror = () => {};

  staleTimer = setInterval(() => {
    if (ws === socket && Date.now() - lastSeen > STALE_MS) {
      cleanup();
      scheduleRetry();
    }
  }, 4000);
}

function onOnline() {
  if (stopped || ws || opening) return;
  if (retryTimer) clearTimeout(retryTimer);
  attempts = 0;
  connect();
}

function start() {
  stopped = false;
  attempts = 0;
  window.addEventListener("online", onOnline);
  document.addEventListener("visibilitychange", onVisible);
  connect();
}

function onVisible() {
  if (document.visibilityState === "visible") onOnline();
}

function stop() {
  stopped = true;
  if (retryTimer) clearTimeout(retryTimer);
  retryTimer = null;
  window.removeEventListener("online", onOnline);
  document.removeEventListener("visibilitychange", onVisible);
  cleanup();
  setStatus("idle");
}

// Escucha eventos del UserChannel. El socket se abre con el primero y se cierra con el último.
export function subscribeCable(listener: (e: CableEvent) => void) {
  eventListeners.add(listener);
  if (eventListeners.size === 1) start();
  return () => {
    eventListeners.delete(listener);
    if (eventListeners.size === 0) stop();
  };
}

// Manda una acción por el canal (p. ej. "typing"). Si no hay socket, no pasa nada (es opcional).
export function performCable(action: string, data: Record<string, unknown> = {}) {
  if (!ws || status !== "open") return false;
  try {
    ws.send(JSON.stringify({ command: "message", identifier: IDENTIFIER, data: JSON.stringify({ action, ...data }) }));
    return true;
  } catch {
    return false;
  }
}
