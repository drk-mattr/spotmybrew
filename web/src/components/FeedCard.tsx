import Link from "next/link";
import type { Checkin } from "@/lib/types";
import { rating, timeAgo } from "@/lib/format";
import Avatar from "./Avatar";
import { ColdBrew, Cup } from "./Icons";
import KindIcon from "./KindIcon";
import ZoomPhoto from "./ZoomPhoto";
import CheckinMenu from "./safety/CheckinMenu";
import LikeButton from "./LikeButton";

function Who({ checkin }: { checkin: Checkin }) {
  const { user, cafe } = checkin;
  return (
    <span className="post-line">
      {user.username ? (
        <Link href={`/u/${user.username}`} className="user">
          @{user.username}
        </Link>
      ) : (
        <strong>Alguien</strong>
      )}
      {" en "}
      <Link href={`/cafeterias/${cafe.id}`} className="cafe">
        {cafe.name}
      </Link>
    </span>
  );
}

// Tarjeta del feed: grande con foto, badge naranja y chip de bebida; compacta si no hay foto.
// `viewerId`: quien ve el feed (para el "⋯" de reportar; no sale en sus propios check-ins).
export default function FeedCard({ checkin, viewerId, admin = false }: { checkin: Checkin; viewerId?: number | null; admin?: boolean }) {
  const menu = <CheckinMenu checkinId={checkin.id} authorId={checkin.user.id} viewerId={viewerId} admin={admin} />;
  const viewer = viewerId != null ? { id: viewerId, username: null } : null;
  const like = <LikeButton checkinId={checkin.id} count={checkin.likes_count} liked={checkin.liked} viewer={viewer} />;
  if (!checkin.photo_url) {
    const cold = checkin.drink?.toLowerCase() === "cold brew";
    const beer = checkin.cafe.kind === "beer";
    return (
      <article className="post compact">
        <div className="post-head">
          <div className="post-tile" style={{ background: cold ? "#26313A" : beer ? "#2e2210" : "var(--photo)" }}>
            {beer ? <KindIcon kind="beer" size={34} color="#F2C27A" width={1.8} /> : cold ? <ColdBrew /> : <Cup />}
          </div>
          <div className="row-main">
            <Who checkin={checkin} />
            <span className="row-sub">{[checkin.drink, timeAgo(checkin.created_at)].filter(Boolean).join(" · ")}</span>
          </div>
          <span className="post-rate">{rating(checkin.rating)}</span>
          {menu}
        </div>
        {checkin.note && <p className="post-note">{checkin.note}</p>}
        <div className="post-actions">{like}</div>
      </article>
    );
  }

  return (
    <article className="post">
      <div className="post-photo">
        <ZoomPhoto
          photo={{
            src: checkin.photo_url,
            alt: `Foto en ${checkin.cafe.name}`,
            caption: `${checkin.user.username ? `@${checkin.user.username} en ` : ""}${checkin.cafe.name} · ★ ${rating(checkin.rating)}`,
            href: `/cafeterias/${checkin.cafe.id}`,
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
            <span style={{ fontSize: 12, color: "var(--muted)" }}>{timeAgo(checkin.created_at)}</span>
          </div>
          {menu}
        </div>
        {checkin.note && <p className="post-note">{checkin.note}</p>}
        <div className="post-actions">{like}</div>
      </div>
    </article>
  );
}
