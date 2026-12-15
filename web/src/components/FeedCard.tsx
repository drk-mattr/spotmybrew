"use client";

import Link from "next/link";
import type { ReactNode } from "react";
import { useT } from "@/i18n/client";
import type { FeedItem } from "@/lib/types";
import { cafeHref, checkinHref } from "@/lib/links";
import { rating, timeAgo } from "@/lib/format";
import MentionText from "./MentionText";
import Avatar from "./Avatar";
import { ColdBrew, Cup, Repost } from "./Icons";
import KindIcon from "./KindIcon";
import ZoomPhoto from "./ZoomPhoto";
import CheckinMenu from "./safety/CheckinMenu";
import LikeButton from "./LikeButton";
import RepostButton from "./RepostButton";
import CommentsButton from "./comments/CommentsButton";
import styles from "./Actions.module.css";

function Who({ checkin }: { checkin: FeedItem }) {
  const t = useT();
  const { user, cafe } = checkin;
  const handle = user.username ? (
    <Link href={`/u/${user.username}`} className="user">
      @{user.username}
    </Link>
  ) : (
    <strong>{t("common.someone")}</strong>
  );
  const place = (
    <Link href={cafeHref(cafe)} className="cafe">
      {cafe.name}
    </Link>
  );
  // "{user} en {place}": el orden lo decide el diccionario.
  const [before, middle, after] = t("common.at", { user: "\u0000", place: "\u0001" }).split(/[\u0000\u0001]/);
  return (
    <span className="post-line">
      {before}
      {handle}
      {middle}
      {place}
      {after}
    </span>
  );
}

// "↻ @ana reposteó": dentro de la tarjeta en el feed; arriba, fuera de ella, en la pestaña Posts del perfil.
function RepostBanner({ by, viewerId, inside = false }: { by: NonNullable<FeedItem["reposted_by"]>; viewerId?: number | null; inside?: boolean }) {
  const t = useT();
  const mine = viewerId != null && by.id === viewerId;
  return (
    <div className={`${styles.repostBanner}${inside ? ` ${styles.repostBannerIn}` : ""}`}>
      <Repost size={14} width={2.4} />
      {mine ? (
        <span>{t("feed.repostedByYou")}</span>
      ) : by.username ? (
        <Link href={`/u/${by.username}`}>{t("feed.repostedBy", { user: by.username })}</Link>
      ) : (
        <span>{t("feed.repostedBy", { user: by.display_name ?? "" })}</span>
      )}
    </div>
  );
}

// Tarjeta del feed: grande con foto, badge naranja y chip de bebida; compacta si no hay foto.
// `viewerId`: quien ve el feed (para el "⋯" de reportar; no sale en sus propios check-ins).
// Acciones: like · comentar (si el autor los habilitó o ya hay) · repost (no en lo tuyo).
// `repostAbove`: la línea de repost va arriba, fuera de la tarjeta (solo en el perfil); en el feed va dentro.
export default function FeedCard({
  checkin,
  viewerId,
  admin = false,
  repostAbove = false,
}: {
  checkin: FeedItem;
  viewerId?: number | null;
  admin?: boolean;
  repostAbove?: boolean;
}) {
  const t = useT();
  const loggedIn = viewerId != null;
  const own = loggedIn && checkin.user.id === viewerId;
  const menu = <CheckinMenu checkinId={checkin.id} link={checkinHref(checkin)} authorId={checkin.user.id} viewerId={viewerId} admin={admin} />;
  const viewer = loggedIn ? { id: viewerId, username: null } : null;
  const commentsCount = checkin.comments_count ?? 0;
  const showComments = Boolean(checkin.comments_enabled) || commentsCount > 0;
  const context = t("common.at", { user: checkin.user.username ? `@${checkin.user.username}` : t("common.someone"), place: checkin.cafe.name });
  const actions = (
    <div className="post-actions">
      <LikeButton checkinId={checkin.id} count={checkin.likes_count} liked={checkin.liked} viewer={viewer} />
      {showComments && (
        <CommentsButton
          target={{ checkinId: checkin.id, enabled: checkin.comments_enabled !== false, context }}
          count={commentsCount}
          viewerId={viewerId ?? null}
        />
      )}
      {!own && <RepostButton checkinId={checkin.id} count={checkin.reposts_count ?? 0} reposted={checkin.reposted} loggedIn={loggedIn} />}
    </div>
  );
  // Perfil: la línea "↻ @ana reposteó" va arriba, fuera de la tarjeta. Feed: dentro, arriba del contenido.
  const inner = checkin.reposted_by && !repostAbove ? <RepostBanner by={checkin.reposted_by} viewerId={viewerId} inside /> : null;
  const withBanner = (card: ReactNode) =>
    checkin.reposted_by && repostAbove ? (
      <div className="post-group">
        <RepostBanner by={checkin.reposted_by} viewerId={viewerId} />
        {card}
      </div>
    ) : (
      card
    );

  if (!checkin.photo_url) {
    const cold = checkin.drink?.toLowerCase() === "cold brew";
    const beer = checkin.cafe.kind === "beer";
    return withBanner(
      <article className="post compact">
        {inner}
        <div className="post-head">
          <div className="post-tile" style={{ background: cold ? "#26313A" : beer ? "#2e2210" : "var(--photo)" }}>
            {beer ? <KindIcon kind="beer" size={34} color="#F2C27A" width={1.8} /> : cold ? <ColdBrew /> : <Cup />}
          </div>
          <div className="row-main">
            <Who checkin={checkin} />
            <span className="row-sub">{[checkin.drink, timeAgo(checkin.created_at, t)].filter(Boolean).join(" · ")}</span>
          </div>
          <span className="post-rate">{rating(checkin.rating)}</span>
          {menu}
        </div>
        {checkin.note && <p className="post-note"><MentionText text={checkin.note} mentions={checkin.mentions} /></p>}
        {actions}
      </article>,
    );
  }

  return withBanner(
    <article className="post">
      {inner && <div style={{ paddingBottom: 10 }}>{inner}</div>}
      <div className="post-photo">
        <ZoomPhoto
          photo={{
            src: checkin.photo_url,
            alt: t("feed.photoAlt", { place: checkin.cafe.name }),
            caption: `${checkin.user.username ? t("common.at", { user: `@${checkin.user.username}`, place: checkin.cafe.name }) : checkin.cafe.name} · ★ ${rating(checkin.rating)}`,
            href: cafeHref(checkin.cafe),
            like: { checkinId: checkin.id, count: checkin.likes_count, liked: checkin.liked, viewer },
          }}
        />
        <span className="post-badge">★ {rating(checkin.rating)}</span>
        {checkin.drink && <span className="post-drink">{checkin.drink}</span>}
      </div>
      <div className="post-body">
        <div className="post-who">
          <Avatar user={checkin.user} size={34} />
          <div style={{ display: "flex", flexDirection: "column", gap: 1, flex: 1, minWidth: 0 }}>
            <Who checkin={checkin} />
            <span style={{ fontSize: 12, color: "var(--muted)" }}>{timeAgo(checkin.created_at, t)}</span>
          </div>
          {menu}
        </div>
        {checkin.note && <p className="post-note"><MentionText text={checkin.note} mentions={checkin.mentions} /></p>}
        {actions}
      </div>
    </article>,
  );
}
