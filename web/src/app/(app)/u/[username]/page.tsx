import Link from "next/link";
import { api } from "@/lib/api";
import { rating, timeAgo } from "@/lib/format";
import type { Checkin, Me, Page, User } from "@/lib/types";
import Avatar from "@/components/Avatar";
import FollowButton from "@/components/FollowButton";
import LogoutButton from "@/components/LogoutButton";

export default async function UserPage({ params }: { params: Promise<{ username: string }> }) {
  const { username } = await params;
  const name = encodeURIComponent(username);
  const [me, user, history] = await Promise.all([
    api<Me>("/v1/me"),
    api<User>(`/v1/users/${name}`),
    api<Page<Checkin>>(`/v1/users/${name}/checkins`),
  ]);
  const isMe = me.id === user.id;

  return (
    <main className="page" style={{ gap: 20 }}>
      <div style={{ display: "flex", alignItems: "center", gap: 16 }}>
        <Avatar user={user} large />
        <div style={{ display: "flex", flexDirection: "column", gap: 4, flex: 1, minWidth: 0 }}>
          <h1 className="title" style={{ fontSize: 26 }}>
            {user.display_name || user.username}
          </h1>
          <span className="muted">@{user.username}</span>
        </div>
        {isMe ? <LogoutButton /> : <FollowButton username={user.username!} initial={!!user.following} />}
      </div>

      <div className="stats">
        <div><b>{user.checkins_count}</b><span>Check-ins</span></div>
        <div><b>{user.cafes_count}</b><span>Cafeterías</span></div>
        <div><b>{user.following_count}</b><span>Siguiendo</span></div>
        <div><b>{user.followers_count}</b><span>Seguidores</span></div>
      </div>

      <span className="label">Historial</span>
      {history.items.length === 0 && <p className="muted">{isMe ? "Aún no calificas ninguna cafetería." : "Aún no tiene check-ins."}</p>}
      <div style={{ display: "flex", flexDirection: "column", gap: 8 }}>
        {history.items.map((c) => (
          <Link key={c.id} href={`/cafeterias/${c.cafe.id}`} className="row">
            <div className="row-main">
              <span className="row-name">{c.cafe.name}</span>
              <span className="muted small">
                {timeAgo(c.created_at)}
                {c.drink ? ` · ${c.drink}` : ""}
              </span>
            </div>
            <strong>
              <span style={{ color: "var(--star)" }}>★</span> {rating(c.rating)}
            </strong>
          </Link>
        ))}
      </div>
    </main>
  );
}
