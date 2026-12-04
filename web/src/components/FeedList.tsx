"use client";

import { useState } from "react";
import { useT } from "@/i18n/client";
import { clientApi } from "@/lib/client";
import type { FeedItem, FeedPage } from "@/lib/types";
import FeedCard from "./FeedCard";

const keyOf = (c: FeedItem) => String(c.feed_id ?? `${c.id}:${c.reposted_by?.id ?? ""}`);

// Lista del feed "Para ti" con "Ver más" por `cursor` (opaco). Con el API anterior (next_before) también pagina.
export default function FeedList({ initial, query, viewerId, admin }: { initial: FeedPage; query: string; viewerId: number; admin: boolean }) {
  const t = useT();
  const [items, setItems] = useState(initial.items);
  const [cursor, setCursor] = useState<string | null>(initial.next_cursor ?? null);
  const [before, setBefore] = useState<number | null>(initial.next_cursor ? null : (initial.next_before ?? null));
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState<string | null>(null);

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

  return (
    <div className="feed">
      {items.map((c) => (
        <FeedCard key={keyOf(c)} checkin={c} viewerId={viewerId} admin={admin} />
      ))}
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
