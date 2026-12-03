"use client";

import { useCallback, useEffect, useState } from "react";
import { clientApi } from "@/lib/client";

type PageOf<T> = { items: T[]; next_before: number | null };

// Lista paginada con `before` (30 por página en el API). Se recarga cuando cambia `path`; null = no pedir nada.
export function usePaged<T extends { id: number }>(path: string | null) {
  const [items, setItems] = useState<T[]>([]);
  const [next, setNext] = useState<number | null>(null);
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [nonce, setNonce] = useState(0);

  useEffect(() => {
    let alive = true;
    const t = setTimeout(async () => {
      if (!path) {
        setItems([]);
        setNext(null);
        setError(null);
        return;
      }
      setLoading(true);
      setError(null);
      try {
        const page = await clientApi<PageOf<T>>(path);
        if (!alive) return;
        setItems(page.items ?? []);
        setNext(page.next_before ?? null);
      } catch (e) {
        if (alive) setError(e instanceof Error ? e.message : "Error");
      } finally {
        if (alive) setLoading(false);
      }
    }, 0);
    return () => {
      alive = false;
      clearTimeout(t);
    };
  }, [path, nonce]);

  const more = useCallback(async () => {
    if (!path || next == null) return;
    setLoading(true);
    try {
      const page = await clientApi<PageOf<T>>(`${path}${path.includes("?") ? "&" : "?"}before=${next}`);
      setItems((s) => [...s, ...page.items.filter((i) => !s.some((x) => x.id === i.id))]);
      setNext(page.next_before ?? null);
    } catch (e) {
      setError(e instanceof Error ? e.message : "Error");
    } finally {
      setLoading(false);
    }
  }, [path, next]);

  const remove = useCallback((id: number) => setItems((s) => s.filter((i) => i.id !== id)), []);
  const update = useCallback((id: number, patch: Partial<T>) => setItems((s) => s.map((i) => (i.id === id ? { ...i, ...patch } : i))), []);
  const reload = useCallback(() => setNonce((n) => n + 1), []);

  return { items, next, loading, error, more, remove, update, reload };
}
