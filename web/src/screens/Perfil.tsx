import Link from "next/link";
import type { Checkin, Page, User } from "@/lib/types";
import { rating } from "@/lib/format";
import Avatar from "@/components/Avatar";
import EditProfile from "@/components/EditProfile";
import FollowButton from "@/components/FollowButton";
import FollowStats from "@/components/people/FollowStats";
import PhotoGrid from "@/components/PhotoGrid";
import FeedCard from "@/components/FeedCard";
import Favoritos from "@/components/Favoritos";
import type { ComponentProps } from "react";
import ProfileMenu from "@/components/safety/ProfileMenu";
import { getT } from "@/i18n/server";
import { loginHref } from "@/lib/links";

// Público: sin sesión, "Seguir" lleva a /entrar y regresa a este perfil.
// Con sesión, en perfiles ajenos sale el "⋯" (reportar / bloquear) y el de cada check-in.
export default async function Perfil({
  user,
  history,
  isMe,
  loggedIn = true,
  viewerId,
  viewerUsername,
  favorites,
  admin = false,
}: {
  user: User;
  history: Page<Checkin>;
  isMe: boolean;
  loggedIn?: boolean;
  viewerId?: number | null;
  viewerUsername?: string | null;
  favorites?: ComponentProps<typeof Favoritos> | null;
  // Quien ve es admin (contrato v5): "Banear (admin)" y "Borrar (admin)".
  admin?: boolean;
}) {
  const t = await getT();
  const blocked = !isMe && Boolean(user.blocked);
  const viewer = loggedIn && viewerId != null ? { id: viewerId, username: viewerUsername ?? null } : null;

  return (
    <main className="profile">
      <section className="profile-band">
      <div className="wrap profile-head">
      <div className="profile-id">
        <Avatar user={user} size={76} accent />
        <div style={{ display: "flex", flexDirection: "column", gap: 2, flex: 1, minWidth: 0 }}>
          <h1 className="h1" style={{ fontSize: 30, letterSpacing: "-0.03em", overflowWrap: "anywhere" }}>
            {user.display_name || user.username}
          </h1>
          <span style={{ fontSize: 15, color: "var(--muted)" }}>@{user.username}</span>
        </div>
        {isMe ? (
          <EditProfile user={user} />
        ) : loggedIn ? (
          <>
            {!blocked && <FollowButton username={user.username!} initial={!!user.following} />}
            <ProfileMenu username={user.username!} blocked={blocked} admin={admin} />
          </>
        ) : (
          <Link href={loginHref(`/u/${user.username}`)} className="pill on">
            {t("people.follow")}
          </Link>
        )}
      </div>

      <div className="stat-card">
        <div style={{ display: "flex", alignItems: "baseline", gap: 10 }}>
          <span className="d" style={{ fontSize: 72, lineHeight: 0.85, letterSpacing: "-0.05em", color: "var(--accent)" }}>
            {t.n(user.cafes_count)}
          </span>
          <span className="d" style={{ fontSize: 20, lineHeight: 1.1 }}>
            {t("profile.placesLine1", { count: user.cafes_count })}
            <br />
            {t("profile.placesLine2", { count: user.cafes_count })}
          </span>
        </div>
        <div className="stat-grid">
          <div>
            <b>{t.n(user.checkins_count)}</b>
            <span>{t("profile.checkins")}</span>
          </div>
          <FollowStats username={user.username ?? ""} followers={user.followers_count} following={user.following_count} viewer={viewer} />
        </div>
        {/* Contrato v8: si todavía no sigues a nadie, a la lista de sugerencias. */}
        {isMe && user.following_count === 0 && (
          <Link href="/buscar?tab=personas" className="pill on" style={{ alignSelf: "flex-start" }}>
            {t("suggest.findPeople")}
          </Link>
        )}
      </div>

      </div>
      </section>

      <section className="wrap profile-body">
      {blocked ? (
        <p className="muted" role="status" style={{ margin: 0 }}>
          {t("safety.blockedNote")}
        </p>
      ) : (
      <>
      {isMe && favorites && <Favoritos {...favorites} />}
      <PhotoGrid
        title={isMe ? t("profile.yourPhotos") : t("profile.photos")}
        max={10}
        photos={history.items
          .filter((c) => c.photo_url)
          .map((c) => ({ src: c.photo_url!, alt: t("profile.photoAt", { place: c.cafe.name }), caption: `${c.cafe.name} · ★ ${rating(c.rating)}`, href: `/cafeterias/${c.cafe.id}`, like: { checkinId: c.id, count: c.likes_count, liked: c.liked, viewer } }))}
      />
      <span className="eyebrow">{isMe ? t("profile.yourRatings") : t("profile.ratings")}</span>
      {history.items.length === 0 ? (
        <p className="muted" style={{ margin: 0 }}>
          {isMe ? t("profile.emptyMine") : t("profile.empty")}
        </p>
      ) : (
        <div className="feed">
          {history.items.map((c) => (
            <FeedCard key={c.id} checkin={c} viewerId={loggedIn ? viewerId : null} admin={admin} />
          ))}
          {history.next_before && (
            <Link className="btn dark" href={`/u/${user.username}?before=${history.next_before}`}>
              {t("common.more")}
            </Link>
          )}
        </div>
      )}
      </>
      )}
      </section>
    </main>
  );
}
