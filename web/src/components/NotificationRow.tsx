"use client";

import Link from "next/link";
import { useState } from "react";
import { clientApi } from "@/lib/client";
import { NOTIF } from "@/lib/copy";
import { timeAgo } from "@/lib/format";
import type { AppNotification, LikeSubject } from "@/lib/types";
import { KIND, kindOf } from "@/lib/kinds";
import KindIcon from "./KindIcon";
import { Heart } from "./Icons";
import Avatar from "./Avatar";

export const KNOWN_KINDS = new Set(["follow", "like"]);

// Una notificación: avatar, "@ana te empezó a seguir", hace cuánto, punto si es nueva y "Seguir también".
// La fila lleva al perfil; el botón va aparte para no anidar elementos interactivos.
// "@ana le dio like a tu calificación de Latte en Café La Mesa": lleva al lugar con ese check-in resaltado
// y muestra la foto (o el ícono del tipo) a la derecha.
function LikeRow({ item, fresh, onNavigate }: { item: AppNotification; fresh: boolean; onNavigate?: () => void }) {
  const { actor } = item;
  const subject = item.subject as LikeSubject | null;
  if (!subject?.cafe) return null;
  const kind = kindOf(subject.cafe.kind);
  const handle = actor.username ? `@${actor.username}` : actor.display_name || "Alguien";
  return (
    <li className={fresh ? "notif fresh" : "notif"}>
      <Link href={`/cafeterias/${subject.cafe.id}?checkin=${subject.id}`} className="notif-main" onClick={onNavigate}>
        <span className="notif-avatar">
          <Avatar user={actor} size={40} />
          <span className="notif-kind-badge" aria-hidden="true">
            <Heart size={11} width={2.4} filled />
          </span>
        </span>
        <span className="notif-text">
          <span>
            <b>{handle}</b> {NOTIF.liked(subject.drink, subject.cafe.name)}
          </span>
          <span className="notif-meta">
            <time dateTime={item.created_at}>{timeAgo(item.created_at)}</time>
          </span>
        </span>
        <span className="notif-thumb" style={{ ["--k" as string]: KIND[kind].color }} aria-hidden="true">
          {/* eslint-disable-next-line @next/next/no-img-element */}
          {subject.photo_url ? <img src={subject.photo_url} alt="" loading="lazy" /> : <KindIcon kind={kind} size={20} width={2} />}
        </span>
      </Link>
      {fresh && <span className="notif-dot" role="img" aria-label="Nueva" />}
    </li>
  );
}

export default function NotificationRow(props: { item: AppNotification; fresh: boolean; onNavigate?: () => void }) {
  if (props.item.kind === "like") return <LikeRow {...props} />;
  if (props.item.kind === "follow") return <FollowRow {...props} />;
  return null;
}

function FollowRow({ item, fresh, onNavigate }: { item: AppNotification; fresh: boolean; onNavigate?: () => void }) {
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
