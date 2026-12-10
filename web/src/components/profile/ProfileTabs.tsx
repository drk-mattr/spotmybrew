"use client";

import Link from "next/link";
import { useState, type ComponentProps } from "react";
import { useT } from "@/i18n/client";
import { clientApi } from "@/lib/client";
import { rating } from "@/lib/format";
import type { FeedItem, FeedPage } from "@/lib/types";
import { cafeHref } from "@/lib/links";
import FeedCard from "../FeedCard";
import Favoritos from "../Favoritos";
import Lightbox, { type Photo } from "../Lightbox";
import { PROFILE_TABS, type ProfileTab } from "./tabs";


const keyOf = (c: FeedItem) => String(c.feed_id ?? `${c.id}:${c.reposted_by?.id ?? ""}`);

// Pestañas del perfil. Posts: sus check-ins y reposts (GET /v1/users/:u/checkins, ya mezclados por fecha) con la
// misma tarjeta del feed. Fotos: las fotos de SUS check-ins (no las de reposts) en cuadrícula de 3. Favoritos: solo en
// el tuyo. Las dos primeras comparten la misma lista paginada por `next_cursor`.
export default function ProfileTabs({
  username,
  initial,
  isMe,
  viewerId,
  admin,
  favorites,
  initialTab,
}: {
  username: string;
  initial: FeedPage;
  isMe: boolean;
  viewerId: number | null;
  admin: boolean;
  favorites: ComponentProps<typeof Favoritos> | null;
  initialTab?: ProfileTab;
}) {
  const t = useT();
  const tabs = PROFILE_TABS.filter((k) => k !== "favoritos" || favorites);
  const [tab, setTab] = useState<ProfileTab>(initialTab && tabs.includes(initialTab) ? initialTab : "posts");
  const [items, setItems] = useState(initial.items);
  const [cursor, setCursor] = useState<string | null>(initial.next_cursor ?? null);
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [open, setOpen] = useState<number | null>(null);

  function select(k: ProfileTab) {
    setTab(k);
    // La pestaña queda en la URL (recargar o compartir abre la misma) sin volver a pedir la página.
    const url = new URL(window.location.href);
    if (k === "posts") url.searchParams.delete("tab");
    else url.searchParams.set("tab", k);
    window.history.replaceState(window.history.state, "", url);
  }

  async function more() {
    if (!cursor) return;
    setLoading(true);
    setError(null);
    try {
      const page = await clientApi<FeedPage>(`/users/${encodeURIComponent(username)}/checkins?cursor=${encodeURIComponent(cursor)}`);
      setItems((s) => {
        const seen = new Set(s.map(keyOf));
        return [...s, ...(page.items ?? []).filter((c) => !seen.has(keyOf(c)))];
      });
      setCursor(page.next_cursor ?? null);
    } catch (e) {
      setError(e instanceof Error && e.message ? e.message : t("common.failed"));
    } finally {
      setLoading(false);
    }
  }

  const viewer = viewerId != null ? { id: viewerId, username: null } : null;
  const photos: Photo[] = items
    .filter((c) => c.photo_url && !c.reposted_by)
    .map((c) => ({
      src: c.photo_url!,
      alt: t("profile.photoAt", { place: c.cafe.name }),
      caption: `${c.cafe.name} · ★ ${rating(c.rating)}`,
      href: cafeHref(c.cafe),
      like: { checkinId: c.id, count: c.likes_count, liked: c.liked, viewer },
    }));

  const moreButton = cursor && (
    <>
      {error && (
        <p className="error" role="alert" style={{ textAlign: "center" }}>
          {error}
        </p>
      )}
      <button type="button" className="btn dark" onClick={more} disabled={loading}>
        {loading ? t("common.loading") : error ? t("common.retry") : t("common.more")}
      </button>
    </>
  );

  const label = { posts: t("profile.tabPosts"), fotos: t("profile.tabPhotos"), favoritos: t("profile.tabFavorites") };

  return (
    <>
      <div className="profile-tabs" role="tablist" aria-label={t("profile.tabsLabel")}>
        {tabs.map((k) => (
          <button key={k} type="button" role="tab" id={`ptab-${k}`} aria-controls={`ppanel-${k}`} aria-selected={tab === k} onClick={() => select(k)}>
            <TabIcon tab={k} />
            {label[k]}
          </button>
        ))}
      </div>

      <div role="tabpanel" id={`ppanel-${tab}`} aria-labelledby={`ptab-${tab}`} className="profile-panel">
        {tab === "posts" &&
          (items.length === 0 && !cursor ? (
            <Empty icon="posts" text={isMe ? t("profile.emptyPostsMine") : t("profile.emptyPosts")} cta={isMe ? { href: "/calificar", label: t("feed.rateCta") } : undefined} />
          ) : (
            <div className="profile-posts">
              {items.map((c) => (
                <FeedCard key={keyOf(c)} checkin={c} viewerId={viewerId} admin={admin} repostAbove />
              ))}
              {moreButton}
            </div>
          ))}

        {tab === "fotos" &&
          (photos.length === 0 && !cursor ? (
            <Empty icon="fotos" text={isMe ? t("profile.emptyPhotosMine") : t("profile.emptyPhotos")} cta={isMe ? { href: "/calificar", label: t("feed.rateCta") } : undefined} />
          ) : (
            <>
              {photos.length > 0 && (
                <div className="profile-grid">
                  {photos.map((p, i) => (
                    <button key={p.src + i} type="button" onClick={() => setOpen(i)} aria-label={t("photos.view", { alt: p.alt })}>
                      {/* eslint-disable-next-line @next/next/no-img-element */}
                      <img src={p.src} alt="" loading="lazy" />
                    </button>
                  ))}
                </div>
              )}
              {moreButton}
              {open != null && <Lightbox photos={photos} index={open} onIndex={setOpen} onClose={() => setOpen(null)} />}
            </>
          ))}

        {tab === "favoritos" && favorites && <Favoritos {...favorites} />}
      </div>
    </>
  );
}

function Empty({ icon, text, cta }: { icon: ProfileTab; text: string; cta?: { href: string; label: string } }) {
  return (
    <div className="profile-empty">
      <span className="profile-empty-icon" aria-hidden="true">
        <TabIcon tab={icon} size={24} />
      </span>
      <p>{text}</p>
      {cta && (
        <Link href={cta.href} className="pill on">
          {cta.label}
        </Link>
      )}
    </div>
  );
}

// Íconos de las pestañas: lista de posts, cuadrícula de fotos y marcador (favoritos).
function TabIcon({ tab, size = 16 }: { tab: ProfileTab; size?: number }) {
  const common = { width: size, height: size, viewBox: "0 0 24 24", fill: "none", stroke: "currentColor", strokeWidth: 2, strokeLinecap: "round" as const, strokeLinejoin: "round" as const, "aria-hidden": true };
  if (tab === "fotos")
    return (
      <svg {...common}>
        <rect x="3" y="3" width="7" height="7" rx="1.5" />
        <rect x="14" y="3" width="7" height="7" rx="1.5" />
        <rect x="3" y="14" width="7" height="7" rx="1.5" />
        <rect x="14" y="14" width="7" height="7" rx="1.5" />
      </svg>
    );
  if (tab === "favoritos")
    return (
      <svg {...common}>
        <path d="M6 3h12v18l-6-4-6 4z" />
      </svg>
    );
  return (
    <svg {...common}>
      <rect x="3" y="4" width="18" height="7" rx="2" />
      <rect x="3" y="14" width="18" height="7" rx="2" />
    </svg>
  );
}

