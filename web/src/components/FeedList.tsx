"use client";

import { Fragment, useState } from "react";
import { useT } from "@/i18n/client";
import { clientApi } from "@/lib/client";
import type { FeedItem, FeedPage } from "@/lib/types";
import FeedCard from "./FeedCard";
import { SuggestionsCarousel } from "./people/Suggestions";

const keyOf = (c: FeedItem) => String(c.feed_id ?? `${c.id}:${c.reposted_by?.id ?? ""}`);

// Lista del feed "Para ti" con "Ver más" por `cursor` (opaco). Con el API anterior (next_before) también pagina.
// `suggestAt`: después de cuántas tarjetas va el carrusel "Sugerencias para ti" (0 = hasta arriba; contrato v8).
export default function FeedList({ initial, query, viewerId, admin, suggestAt = 3 }: { initial: FeedPage; query: string; viewerId: number; admin: boolean; suggestAt?: number }) {
  const t = useT();
  const [items, setItems] = useState(initial.items);
  const [cursor, setCursor] = useState<string | null>(initial.next_cursor ?? null);
  const [before, setBefore] = useState<number | null>(initial.next_cursor ? null : (initial.next_before ?? null));
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState<string | null>(null);
  // Recargar (router.refresh, p. ej. clic en "Feed" estando en el feed) trae otra primera página: se empieza de nuevo.
  const [shown, setShown] = useState(initial);
  if (shown !== initial) {
    setShown(initial);
    setItems(initial.items);
    setCursor(initial.next_cursor ?? null);
    setBefore(initial.next_cursor ? null : (initial.next_before ?? null));
    setError(null);
  }

  async function more() {
    setLoading(true);
    setError(null);
    try {
      const next = cursor ? `cursor=${encodeURIComponent(cursor)}` : `before=${before}`;
      const page = await clientApi<FeedPage>(`/feed?${query}&${next}`);
      setItems((s) => {
        const seen = new Set(s.map(keyOf));
        return [...s, ...(page.items ?? []).filter((c) => !seen.has(keyOf(c)))];
      });
      setCursor(page.next_cursor ?? null);
      setBefore(page.next_cursor ? null : (page.next_before ?? null));
    } catch (e) {
      setError(e instanceof Error && e.message ? e.message : t("common.failed"));
    } finally {
      setLoading(false);
    }
  }

  const suggestPos = Math.min(suggestAt, items.length);

  return (
    <div className="feed">
      {items.map((c, i) => (
        <Fragment key={keyOf(c)}>
          {i === suggestPos && <SuggestionsCarousel />}
          <FeedCard checkin={c} viewerId={viewerId} admin={admin} />
        </Fragment>
      ))}
      {suggestPos === items.length && <SuggestionsCarousel />}
      {error && (
        <p className="error" role="alert" style={{ textAlign: "center" }}>
          {error}
        </p>
      )}
      {(cursor || before != null) && (
        <button type="button" className="btn dark" onClick={more} disabled={loading}>
          {loading ? t("common.loading") : error ? t("common.retry") : t("common.more")}
        </button>
      )}
    </div>
  );
}
