"use client";

import { useEffect, useState } from "react";

// Link corto (https://spotmybrew.com/s/<code>) para compartir `path` ("/cafeterias/<slug>", "/u/<username>"…).
// El API reutiliza el mismo link para la misma persona, destino y canal, así que pedirlo al montar no crea basura.
// Si falla, null: quien comparte usa la URL completa.
const cache = new Map<string, Promise<string | null>>();

export function shortenPath(path: string, channel = "web"): Promise<string | null> {
  const key = `${channel}|${path}`;
  let p = cache.get(key);
  if (!p) {
    p = fetch("/api/v1/links", { method: "POST", headers: { "Content-Type": "application/json" }, body: JSON.stringify({ path, channel }) })
      .then(async (res) => (res.ok ? ((await res.json()) as { url?: string }).url ?? null : null))
      .catch(() => null);
    p.then((url) => url ?? cache.delete(key));
    cache.set(key, p);
  }
  return p;
}

// Lo pide al montar (compartir tiene que pasar en el mismo toque: si esperamos al API, Safari bloquea la hoja).
export function useShortUrl(path: string | null | undefined, channel = "web") {
  const [url, setUrl] = useState<string | null>(null);
  useEffect(() => {
    if (!path) return;
    let alive = true;
    shortenPath(path, channel).then((u) => alive && setUrl(u));
    return () => {
      alive = false;
    };
  }, [path, channel]);
  return url;
}
