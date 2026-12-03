"use client";

import Link from "next/link";
import { useState } from "react";
import { clientApi } from "@/lib/client";
import { NOTIF, OWNER } from "@/lib/copy";
import { timeAgo } from "@/lib/format";
import type { AppNotification, ClaimSubject, LikeSubject, User } from "@/lib/types";
import { KIND, kindOf } from "@/lib/kinds";
import KindIcon from "./KindIcon";
import { Check, Close, Heart } from "./Icons";
import Avatar from "./Avatar";

export const KNOWN_KINDS = new Set(["follow", "like", "claim"]);

// Una notificación: avatar, "@ana te empezó a seguir", hace cuánto, punto si es nueva y "Seguir también".
// La fila lleva al perfil; el botón va aparte para no anidar elementos interactivos.
// "@ana le dio like a tu calificación de Latte en Café La Mesa": lleva al lugar con ese check-in resaltado
// y muestra la foto (o el ícono del tipo) a la derecha.
function LikeRow({ item, fresh, onNavigate }: { item: AppNotification; fresh: boolean; onNavigate?: () => void }) {
  const actor = item.actor as User;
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
  if (props.item.kind === "claim") return <ClaimRow {...props} />;
  if (!props.item.actor) return null;
  if (props.item.kind === "like") return <LikeRow {...props} />;
  if (props.item.kind === "follow") return <FollowRow {...props} />;
  return null;
}

function FollowRow({ item, fresh, onNavigate }: { item: AppNotification; fresh: boolean; onNavigate?: () => void }) {
  const actor = item.actor as User;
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

// "Ya eres dueño de Café La Mesa en SpotMyBrew" / "No pudimos confirmar que Café La Mesa es tuyo". Lleva al lugar.
function ClaimRow({ item, fresh, onNavigate }: { item: AppNotification; fresh: boolean; onNavigate?: () => void }) {
  const subject = item.subject as ClaimSubject | null;
  if (!subject?.id || !subject.name) return null;
  const kind = kindOf(subject.kind);
  const ok = subject.status === "approved";
  return (
    <li className={fresh ? "notif fresh" : "notif"}>
      <Link href={`/cafeterias/${subject.id}`} className="notif-main" onClick={onNavigate}>
        <span className="notif-avatar">
          <span className="notif-claim-icon" style={{ ["--k" as string]: KIND[kind].color }} aria-hidden="true">
            <KindIcon kind={kind} size={20} width={2} />
          </span>
          <span className={ok ? "notif-kind-badge ok" : "notif-kind-badge no"} aria-hidden="true">
            {ok ? <Check size={11} width={3} /> : <Close size={11} width={3} />}
          </span>
        </span>
        <span className="notif-text">
          <span>{ok ? OWNER.claimed(subject.name) : OWNER.rejected(subject.name)}</span>
          <span className="notif-meta">
            <time dateTime={item.created_at}>{timeAgo(item.created_at)}</time>
          </span>
        </span>
      </Link>
      {fresh && <span className="notif-dot" role="img" aria-label="Nueva" />}
    </li>
  );
}
