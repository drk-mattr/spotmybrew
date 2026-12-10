import Link from "next/link";
import type { ComponentProps } from "react";
import { followStatusOf, type FeedPage, type User } from "@/lib/types";
import Avatar from "@/components/Avatar";
import EditProfile from "@/components/EditProfile";
import FollowButton from "@/components/FollowButton";
import FollowStats from "@/components/people/FollowStats";
import LockBadge from "@/components/people/LockBadge";
import { Lock } from "@/components/Icons";
import Favoritos from "@/components/Favoritos";
import ShareButton from "@/components/ShareButton";
import ProfileMenu from "@/components/safety/ProfileMenu";
import MessageButton from "@/components/profile/MessageButton";
import InviteButton from "@/components/profile/InviteButton";
import ProfileTabs from "@/components/profile/ProfileTabs";
import type { ProfileTab } from "@/components/profile/tabs";
import { getT } from "@/i18n/server";
import { loginHref } from "@/lib/links";

// Perfil (web): una columna centrada como en el app. Encabezado (foto, nombre, @usuario, números y acciones)
// y abajo las pestañas Posts · Fotos · Favoritos (Favoritos solo en el tuyo: son privados).
// Público: sin sesión, "Seguir" lleva a /entrar y regresa a este perfil.
export default async function Perfil({
  user,
  history,
  isMe,
  loggedIn = true,
  viewerId,
  viewerUsername,
  favorites,
  admin = false,
  inviteUrl,
  tab,
  locked = false,
}: {
  user: User;
  history: FeedPage;
  isMe: boolean;
  loggedIn?: boolean;
  viewerId?: number | null;
  viewerUsername?: string | null;
  favorites?: ComponentProps<typeof Favoritos> | null;
  // Quien ve es admin (contrato v5): "Banear (admin)" y "Borrar (admin)".
  admin?: boolean;
  // Contrato v8: tu link de invitación (solo en tu perfil).
  inviteUrl?: string | null;
  tab?: ProfileTab;
  // Contrato v10: cuenta privada que no sigues → encabezado normal y candado en lugar de las pestañas.
  locked?: boolean;
}) {
  const t = await getT();
  const blocked = !isMe && Boolean(user.blocked);
  const viewer = loggedIn && viewerId != null ? { id: viewerId, username: viewerUsername ?? null } : null;
  const name = user.display_name || user.username || "";
  const path = `/u/${user.username}`;

  return (
    <main className="profile">
      <header className="wrap profile-col profile-head">
        <Avatar user={user} size={96} accent />
        <div className="profile-names">
          <h1 className="h1">
            {name}
            {user.private && <LockBadge size={18} />}
          </h1>
          {user.username && <span className="profile-handle">@{user.username}</span>}
        </div>

        <div className="profile-stats">
          <div className="profile-stat">
            <b>{t.n(user.checkins_count)}</b>
            <span>{t("profile.statRatings", { count: user.checkins_count })}</span>
          </div>
          <div className="profile-stat">
            <b>{t.n(user.cafes_count)}</b>
            <span>{t("profile.statPlaces", { count: user.cafes_count })}</span>
          </div>
          <FollowStats username={user.username ?? ""} followers={user.followers_count} following={user.following_count} viewer={viewer} className="profile-stat link" locked={locked} />
        </div>

        <div className="profile-actions">
          {isMe ? (
            <>
              <EditProfile user={user} />
              {inviteUrl ? <InviteButton url={inviteUrl} /> : <ShareButton title={name} path={path} className="pill" />}
            </>
          ) : !loggedIn ? (
            <>
              <Link href={loginHref(path)} className="pill on">
                {t("people.follow")}
              </Link>
              <ShareButton title={name} path={path} className="pill" />
            </>
          ) : (
            <>
              {!blocked && <FollowButton username={user.username!} initial={followStatusOf(user)} isPrivate={Boolean(user.private)} />}
              {!blocked && user.username && <MessageButton username={user.username} />}
              <ProfileMenu username={user.username!} blocked={blocked} admin={admin} />
            </>
          )}
        </div>
        {/* Contrato v8: si todavía no sigues a nadie, a la lista de sugerencias. */}
        {isMe && user.following_count === 0 && (
          <Link href="/buscar?tab=personas" className="profile-find">
            {t("suggest.findPeople")}
          </Link>
        )}
      </header>

      <section className="wrap profile-col profile-body">
        {blocked ? (
          <p className="profile-empty" role="status">
            {t("safety.blockedNote")}
          </p>
        ) : locked ? (
          <div className="profile-empty profile-locked" role="status">
            <span className="profile-empty-icon" aria-hidden="true">
              <Lock size={24} />
            </span>
            <p>
              <b>{t("profile.lockedTitle")}</b>
              <br />
              {!loggedIn ? t("profile.lockedLogin") : user.follow_status === "requested" ? t("profile.lockedRequested") : t("profile.lockedHint")}
            </p>
          </div>
        ) : (
          <ProfileTabs
            username={user.username ?? ""}
            initial={history}
            isMe={isMe}
            viewerId={loggedIn ? (viewerId ?? null) : null}
            admin={admin}
            favorites={isMe ? (favorites ?? null) : null}
            initialTab={tab}
          />
        )}
      </section>
    </main>
  );
}
