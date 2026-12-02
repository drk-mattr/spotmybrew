import Link from "next/link";
import type { Checkin, Page, User } from "@/lib/types";
import { dayLabel, rating } from "@/lib/format";
import Avatar from "@/components/Avatar";
import EditProfile from "@/components/EditProfile";
import FollowButton from "@/components/FollowButton";
import KindIcon from "@/components/KindIcon";
import PhotoGrid from "@/components/PhotoGrid";
import { loginHref } from "@/lib/links";
import { KIND, kindOf } from "@/lib/kinds";

// Público: sin sesión, "Seguir" lleva a /entrar y regresa a este perfil.
export default function Perfil({ user, history, isMe, loggedIn = true }: { user: User; history: Page<Checkin>; isMe: boolean; loggedIn?: boolean }) {
  const one = user.cafes_count === 1;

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
          <EditProfile username={user.username ?? ""} />
        ) : loggedIn ? (
          <FollowButton username={user.username!} initial={!!user.following} />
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
          <div>
            <b>{user.following_count}</b>
            <span>Siguiendo</span>
          </div>
          <div>
            <b>{user.followers_count}</b>
            <span>Seguidores</span>
          </div>
        </div>
      </div>

      </div>
      </section>

      <section className="wrap profile-body">
      <PhotoGrid
        title={isMe ? "TUS FOTOS" : "FOTOS"}
        max={10}
        photos={history.items
          .filter((c) => c.photo_url)
          .map((c) => ({ src: c.photo_url!, alt: `Foto en ${c.cafe.name}`, caption: `${c.cafe.name} · ★ ${rating(c.rating)}`, href: `/cafeterias/${c.cafe.id}` }))}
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
            return (
              <Link key={c.id} href={`/cafeterias/${c.cafe.id}`} className="row hist-card" style={{ ["--k" as string]: KIND[kind].color }}>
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
          })}
        </div>
      )}
      </section>
    </main>
  );
}
