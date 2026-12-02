"use client";

import Link from "next/link";
import { useState } from "react";
import { clientApi } from "@/lib/client";
import { NOTIF } from "@/lib/copy";
import { timeAgo } from "@/lib/format";
import type { AppNotification } from "@/lib/types";
import Avatar from "./Avatar";

export const KNOWN_KINDS = new Set(["follow"]);

// Una notificación: avatar, "@ana te empezó a seguir", hace cuánto, punto si es nueva y "Seguir también".
// La fila lleva al perfil; el botón va aparte para no anidar elementos interactivos.
export default function NotificationRow({ item, fresh, onNavigate }: { item: AppNotification; fresh: boolean; onNavigate?: () => void }) {
  const { actor } = item;
  const [following, setFollowing] = useState(Boolean(actor.following));
  const [busy, setBusy] = useState(false);
  const handle = actor.username ? `@${actor.username}` : actor.display_name || "Alguien";
  const href = actor.username ? `/u/${actor.username}` : null;

  async function toggle() {
    if (!actor.username) return;
    setBusy(true);
    try {
      await clientApi(`/users/${encodeURIComponent(actor.username)}/follow`, { method: following ? "DELETE" : "POST" });
      setFollowing(!following);
    } finally {
      setBusy(false);
    }
  }

  const body = (
    <>
      <Avatar user={actor} size={40} />
      <span className="notif-text">
        <span>
          <b>{handle}</b> {NOTIF.followed}
        </span>
        <span className="notif-meta">
          <time dateTime={item.created_at}>{timeAgo(item.created_at)}</time>
          {!following && actor.username && <span className="notif-hint"> · {NOTIF.followBackHint}</span>}
        </span>
      </span>
    </>
  );

  return (
    <li className={fresh ? "notif fresh" : "notif"}>
      {href ? (
        <Link href={href} className="notif-main" onClick={onNavigate}>
          {body}
        </Link>
      ) : (
        <div className="notif-main">{body}</div>
      )}
      {fresh && <span className="notif-dot" role="img" aria-label="Nueva" />}
      {actor.username && (
        <button type="button" className={following ? "notif-follow" : "notif-follow on"} disabled={busy} onClick={toggle} aria-pressed={following}>
          {following ? NOTIF.following : NOTIF.followBack}
        </button>
      )}
    </li>
  );
}
