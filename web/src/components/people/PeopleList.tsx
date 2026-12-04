"use client";

import { useCallback, useEffect, useRef, useState } from "react";
import { clientApi } from "@/lib/client";
import { useT } from "@/i18n/client";
import { Search } from "../Icons";
import PersonRow, { type Person, type Viewer } from "./PersonRow";
import styles from "./People.module.css";

export type PeopleSource = { list: "seguidores" | "siguiendo"; username: string } | { list: "likes"; checkinId: number };
type PageData = { items: Person[]; next_before: number | null };

function path(source: PeopleSource, q: string, before: number | null) {
  const qs = new URLSearchParams();
  if (q) qs.set("q", q);
  if (before != null) qs.set("before", String(before));
  const tail = qs.size ? `?${qs}` : "";
  if (source.list === "likes") return `/checkins/${source.checkinId}/likes${tail}`;
  return `/users/${encodeURIComponent(source.username)}/${source.list === "seguidores" ? "followers" : "following"}${tail}`;
}

// Lista de personas con buscador, scroll infinito (cursor "before") y cambios optimistas.
// `initial`: primera página que ya trajo el servidor (páginas de móvil). `onChanged`: algo cambió (conteos del perfil).
export default function PeopleList({
  source,
  viewer,
  mine = false,
  initial,
  onChanged,
  onNavigate,
}: {
  source: PeopleSource;
  viewer: Viewer;
  mine?: boolean;
  initial?: PageData | null;
  onChanged?: () => void;
  onNavigate?: () => void;
}) {
  const t = useT();
  const [q, setQ] = useState("");
  const [items, setItems] = useState<Person[]>(initial?.items ?? []);
  const [next, setNext] = useState<number | null>(initial ? initial.next_before : null);
  const [status, setStatus] = useState<"loading" | "ready" | "error">(initial ? "ready" : "loading");
  const [loadingMore, setLoadingMore] = useState(false);
  const [attempt, setAttempt] = useState(0);
  const sentinel = useRef<HTMLDivElement>(null);
  const query = useRef("");
  const skipFirst = useRef(Boolean(initial));
  const key = source.list === "likes" ? `likes-${source.checkinId}` : `${source.list}-${source.username}`;

  // Primera página (y cada vez que cambia la búsqueda, con espera corta).
  useEffect(() => {
    if (skipFirst.current) {
      skipFirst.current = false;
      return;
    }
    let alive = true;
    const term = q.trim();
    const timer = setTimeout(
      async () => {
        query.current = term;
        setStatus("loading");
        try {
          const page = await clientApi<PageData>(path(source, term, null));
          if (!alive) return;
          setItems(page.items);
          setNext(page.next_before);
          setStatus("ready");
        } catch {
          if (alive) setStatus("error");
        }
      },
      term ? 250 : 0,
    );
    return () => {
      alive = false;
      clearTimeout(timer);
    };
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [q, key, attempt]);

  const loadMore = useCallback(async () => {
    if (next == null || loadingMore) return;
    setLoadingMore(true);
    try {
      const page = await clientApi<PageData>(path(source, query.current, next));
      setItems((list) => [...list, ...page.items.filter((p) => !list.some((x) => x.id === p.id))]);
      setNext(page.next_before);
    } catch {
      // Se reintenta al volver a llegar al final.
    } finally {
      setLoadingMore(false);
    }
  }, [next, loadingMore, source]);

  useEffect(() => {
    const el = sentinel.current;
    if (!el || next == null) return;
    const io = new IntersectionObserver((entries) => entries.some((e) => e.isIntersecting) && loadMore(), { rootMargin: "240px" });
    io.observe(el);
    return () => io.disconnect();
  }, [next, loadMore, items.length]);

  const change = (p: Person) => {
    setItems((list) => list.map((x) => (x.id === p.id ? p : x)));
    onChanged?.();
  };
  // Quitar seguidor / bloquear: la fila sale al momento; regresa la función para devolverla si el API falla.
  const gone = (p: Person) => {
    let at = -1;
    setItems((list) => {
      at = list.findIndex((x) => x.id === p.id);
      return list.filter((x) => x.id !== p.id);
    });
    onChanged?.();
    return () =>
      setItems((list) => {
        const back = [...list];
        back.splice(at < 0 ? back.length : Math.min(at, back.length), 0, p);
        return back;
      });
  };

  const searchable = source.list !== "likes";
  const term = q.trim();
  const empty =
    source.list === "likes"
      ? t("likes.empty")
      : term
        ? t("people.noMatch", { q: term })
        : source.list === "seguidores"
          ? t(mine ? "people.emptyMineFollowers" : "people.emptyFollowers")
          : t(mine ? "people.emptyMineFollowing" : "people.emptyFollowing");
  const searchIn = t(source.list === "siguiendo" ? "people.searchInFollowing" : "people.searchInFollowers");

  return (
    <>
      {searchable && (
        <label className={`search ${styles.search}`}>
          <Search size={17} />
          <input type="search" value={q} onChange={(e) => setQ(e.target.value)} placeholder={searchIn} aria-label={searchIn} />
        </label>
      )}
      {status === "loading" && items.length === 0 ? (
        <p className={styles.note}>{t("common.loading")}</p>
      ) : status === "error" ? (
        <div className={styles.note}>
          <span>{t("common.failed")}</span>
          <button type="button" className="link-btn" onClick={() => setAttempt((n) => n + 1)}>
            {t("common.retry")}
          </button>
        </div>
      ) : items.length === 0 ? (
        <p className={styles.note}>{empty}</p>
      ) : (
        <ul className={styles.list} aria-busy={status === "loading"}>
          {items.map((p) => (
            <PersonRow
              key={p.id}
              person={p}
              viewer={viewer}
              withMenu={source.list !== "likes"}
              canRemove={mine && source.list === "seguidores"}
              onChange={change}
              onGone={gone}
              onNavigate={onNavigate}
            />
          ))}
        </ul>
      )}
      {next != null && (
        <div ref={sentinel} className={styles.more}>
          {loadingMore ? t("common.loading") : ""}
        </div>
      )}
    </>
  );
}
