import Link from "next/link";
import type { Checkin, Page, User } from "@/lib/types";
import { dayLabel, rating } from "@/lib/format";
import Avatar from "@/components/Avatar";
import EditProfile from "@/components/EditProfile";
import FollowButton from "@/components/FollowButton";
import FollowStats from "@/components/people/FollowStats";
import KindIcon from "@/components/KindIcon";
import PhotoGrid from "@/components/PhotoGrid";
import CheckinMenu from "@/components/safety/CheckinMenu";
import LikeButton from "@/components/LikeButton";
import Favoritos from "@/components/Favoritos";
import type { ComponentProps } from "react";
import ProfileMenu from "@/components/safety/ProfileMenu";
import { SAFETY } from "@/lib/copy";
import { loginHref } from "@/lib/links";
import { KIND, kindOf } from "@/lib/kinds";

// Público: sin sesión, "Seguir" lleva a /entrar y regresa a este perfil.
// Con sesión, en perfiles ajenos sale el "⋯" (reportar / bloquear) y el de cada check-in.
export default function Perfil({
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
  const one = user.cafes_count === 1;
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
            Seguir
          </Link>
        )}
      </div>

      <div className="stat-card">
        <div style={{ display: "flex", alignItems: "baseline", gap: 10 }}>
          <span className="d" style={{ fontSize: 72, lineHeight: 0.85, letterSpacing: "-0.05em", color: "var(--accent)" }}>
            {user.cafes_count}
          </span>
          <span className="d" style={{ fontSize: 20, lineHeight: 1.1 }}>
            {one ? "lugar" : "lugares"}
            <br />
            {one ? "descubierto" : "descubiertos"}
          </span>
        </div>
        <div className="stat-grid">
          <div>
            <b>{user.checkins_count}</b>
            <span>Check-ins</span>
          </div>
          <FollowStats username={user.username ?? ""} followers={user.followers_count} following={user.following_count} viewer={viewer} />
        </div>
      </div>

      </div>
      </section>

      <section className="wrap profile-body">
      {blocked ? (
        <p className="muted" role="status" style={{ margin: 0 }}>
          {SAFETY.blockedNote}
        </p>
      ) : (
      <>
      {isMe && favorites && <Favoritos {...favorites} />}
      <PhotoGrid
        title={isMe ? "TUS FOTOS" : "FOTOS"}
        max={10}
        photos={history.items
          .filter((c) => c.photo_url)
          .map((c) => ({ src: c.photo_url!, alt: `Foto en ${c.cafe.name}`, caption: `${c.cafe.name} · ★ ${rating(c.rating)}`, href: `/cafeterias/${c.cafe.id}`, like: { checkinId: c.id, count: c.likes_count, liked: c.liked, viewer } }))}
      />
      <span className="eyebrow">{isMe ? "TU HISTORIAL" : "HISTORIAL"}</span>
      {history.items.length === 0 ? (
        <p className="muted" style={{ margin: 0 }}>
          {isMe ? "Aún no calificas ningún lugar." : "Aún no tiene check-ins."}
        </p>
      ) : (
        <div className="history-grid">
          {history.items.map((c) => {
            const kind = kindOf(c.cafe.kind);
            const card = (
              <Link key={c.id} href={`/cafeterias/${c.cafe.id}`} className="row hist-card" style={{ ["--k" as string]: KIND[kind].color, flex: 1, minWidth: 0 }}>
                <span className="hist-tile">
                  {/* eslint-disable-next-line @next/next/no-img-element */}
                  {c.photo_url ? <img src={c.photo_url} alt="" loading="lazy" /> : <KindIcon kind={kind} size={22} width={2} />}
                </span>
                <div className="row-main">
                  <span className="row-name">{c.cafe.name}</span>
                  <span className="row-sub">{[dayLabel(c.created_at), c.drink].filter(Boolean).join(" · ")}</span>
                </div>
                <span className="row-rate">{rating(c.rating)}</span>
              </Link>
            );
            return (
              <div key={c.id} className="hist-item">
                {card}
                <LikeButton checkinId={c.id} count={c.likes_count} liked={c.liked} viewer={viewer} />
                {(!isMe || admin) && <CheckinMenu checkinId={c.id} authorId={c.user.id} viewerId={loggedIn ? viewerId : null} admin={admin} />}
              </div>
            );
          })}
        </div>
      )}
      </>
      )}
      </section>
    </main>
  );
}
