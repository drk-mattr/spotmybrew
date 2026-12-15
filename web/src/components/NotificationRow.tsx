"use client";

import Link from "next/link";
import { useT } from "@/i18n/client";
import type { T } from "@/i18n/translate";
import { rating, timeAgo } from "@/lib/format";
import { followStatusOf, type AppNotification, type CheckinSubject, type ClaimSubject, type User } from "@/lib/types";
import { cafeHref, checkinHref } from "@/lib/links";
import { KIND, kindOf } from "@/lib/kinds";
import KindIcon from "./KindIcon";
import { Check, Close, Comment, Heart, Repost, Star } from "./Icons";
import Avatar from "./Avatar";
import RequestActions from "./RequestActions";
import { useFollow } from "./people/useFollow";
import { toast } from "./safety/Toaster";

// Kinds que sabemos pintar; los demás se ignoran (contrato: el API puede agregar más).
export const KNOWN_KINDS = new Set(["follow", "follow_request", "follow_accepted", "invite_joined", "like", "claim", "comment", "mention", "repost", "friend_post"]);

const COMMENT_PREVIEW = 60;
const preview = (text: string) => (text.length > COMMENT_PREVIEW ? `${text.slice(0, COMMENT_PREVIEW).trimEnd()}…` : text);

// Texto de las notificaciones sobre un check-in (like, comment, repost, friend_post).
function checkinText(t: T, kind: string, s: CheckinSubject) {
  const place = s.cafe.name;
  switch (kind) {
    case "comment":
      return t("notif.commented", { place });
    case "mention": {
      const mentioned = s.mentioned_place?.name;
      if (s.comment) return mentioned ? t("notif.mentionedPlaceComment", { mentioned, place }) : t("notif.mentionedComment", { place });
      return mentioned ? t("notif.mentionedPlaceCheckin", { mentioned, place }) : t("notif.mentionedCheckin", { place });
    }
    case "repost":
      return t("notif.reposted", { place });
    case "friend_post":
      return s.drink ? t("notif.friendPostDrink", { drink: s.drink, place, rating: rating(s.rating) }) : t("notif.friendPost", { place, rating: rating(s.rating) });
    default:
      return s.drink ? t("notif.likedDrink", { drink: s.drink, place }) : t("notif.liked", { place });
  }
}

function KindBadge({ kind }: { kind: string }) {
  const icon =
    kind === "comment" || kind === "mention" ? <Comment size={11} width={2.6} /> : kind === "repost" ? <Repost size={11} width={2.6} /> : kind === "friend_post" ? <Star size={11} /> : <Heart size={11} width={2.4} filled />;
  return (
    <span className="notif-kind-badge" data-kind={kind} aria-hidden="true">
      {icon}
    </span>
  );
}

// Una notificación: avatar, "@ana te empezó a seguir", hace cuánto, punto si es nueva y "Seguir también".
// La fila lleva al perfil; el botón va aparte para no anidar elementos interactivos.
// Sobre un check-in ("@ana le dio like / comentó / reposteó tu calificación…", "@ana calificó Latte en Café X ★ 4.5"):
// lleva al lugar con ese check-in resaltado (comment: con sus comentarios abiertos) y muestra la foto a la derecha.
function CheckinRow({ item, fresh, onNavigate }: { item: AppNotification; fresh: boolean; onNavigate?: () => void }) {
  const t = useT();
  const actor = item.actor as User;
  const subject = item.subject as CheckinSubject | null;
  if (!subject?.cafe) return null;
  const kind = kindOf(subject.cafe.kind);
  const handle = actor.username ? `@${actor.username}` : actor.display_name || t("common.someone");
  const body =
    item.kind === "comment" ? (subject.comment?.body ?? subject.body ?? null) : item.kind === "mention" ? (subject.comment?.body ?? subject.note ?? null) : null;
  const openComments = item.kind === "comment" || (item.kind === "mention" && subject.comment);
  const href = checkinHref(subject, openComments ? { comentarios: "1" } : undefined);
  return (
    <li className={fresh ? "notif fresh" : "notif"}>
      <Link href={href} className="notif-main" onClick={onNavigate}>
        <span className="notif-avatar">
          <Avatar user={actor} size={40} />
          <KindBadge kind={item.kind} />
        </span>
        <span className="notif-text">
          <span>
            <b>{handle}</b> {checkinText(t, item.kind, subject)}
            {body && <> “{preview(body)}”</>}
          </span>
          <span className="notif-meta">
            <time dateTime={item.created_at}>{timeAgo(item.created_at, t)}</time>
          </span>
        </span>
        <span className="notif-thumb" style={{ ["--k" as string]: KIND[kind].color }} aria-hidden="true">
          {/* eslint-disable-next-line @next/next/no-img-element */}
          {subject.photo_url ? <img src={subject.photo_url} alt="" loading="lazy" /> : <KindIcon kind={kind} size={20} width={2} />}
        </span>
      </Link>
      {fresh && <span className="notif-dot" role="img" aria-label={t("common.new")} />}
    </li>
  );
}

export default function NotificationRow(props: { item: AppNotification; fresh: boolean; onNavigate?: () => void }) {
  if (props.item.kind === "claim") return <ClaimRow {...props} />;
  if (!props.item.actor) return null;
  // invite_joined (contrato v8): "@beto se unió a SpotMyBrew con tu invitación", con el mismo botón de seguir.
  // follow_accepted (v10): "@ana aceptó tu solicitud". follow_request (v10): "@ana quiere seguirte" con Aceptar / Rechazar.
  if (props.item.kind === "follow" || props.item.kind === "invite_joined" || props.item.kind === "follow_accepted") return <FollowRow {...props} />;
  if (props.item.kind === "follow_request") return <RequestRow {...props} />;
  if (KNOWN_KINDS.has(props.item.kind)) return <CheckinRow {...props} />;
  return null;
}

function FollowRow({ item, fresh, onNavigate }: { item: AppNotification; fresh: boolean; onNavigate?: () => void }) {
  const t = useT();
  const actor = item.actor as User;
  const { status, busy, set } = useFollow(actor.username ?? "", followStatusOf(actor), Boolean(actor.private));
  const handle = actor.username ? `@${actor.username}` : actor.display_name || t("common.someone");
  const href = actor.username ? `/u/${actor.username}` : null;
  const text = item.kind === "invite_joined" ? t("notif.inviteJoined") : item.kind === "follow_accepted" ? t("notif.followAccepted") : t("notif.followed");

  async function toggle() {
    if (!actor.username) return;
    try {
      await set(status === "none");
    } catch (e) {
      toast(e instanceof Error && e.message ? e.message : t("common.tryAgain"));
    }
  }

  const body = (
    <>
      <Avatar user={actor} size={40} />
      <span className="notif-text">
        <span>
          <b>{handle}</b> {text}
        </span>
        <span className="notif-meta">
          <time dateTime={item.created_at}>{timeAgo(item.created_at, t)}</time>
          {status === "none" && actor.username && <span className="notif-hint"> · {t("notif.followBackHint")}</span>}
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
      {fresh && <span className="notif-dot" role="img" aria-label={t("common.new")} />}
      {actor.username && (
        <button type="button" className={status === "none" ? "notif-follow on" : "notif-follow"} disabled={busy} onClick={toggle} aria-pressed={status !== "none"}>
          {status === "following" ? t("notif.following") : status === "requested" ? t("people.requested") : t("notif.followBack")}
        </button>
      )}
    </li>
  );
}

// "@ana quiere seguirte" con Aceptar / Rechazar (si la solicitud sigue pendiente: `follow_request_id`).
function RequestRow({ item, fresh, onNavigate }: { item: AppNotification; fresh: boolean; onNavigate?: () => void }) {
  const t = useT();
  const actor = item.actor as User;
  const handle = actor.username ? `@${actor.username}` : actor.display_name || t("common.someone");
  const body = (
    <>
      <Avatar user={actor} size={40} />
      <span className="notif-text">
        <span>
          <b>{handle}</b> {t("notif.followRequest")}
        </span>
        <span className="notif-meta">
          <time dateTime={item.created_at}>{timeAgo(item.created_at, t)}</time>
        </span>
      </span>
    </>
  );
  return (
    <li className={fresh ? "notif fresh" : "notif"}>
      {actor.username ? (
        <Link href={`/u/${actor.username}`} className="notif-main" onClick={onNavigate}>
          {body}
        </Link>
      ) : (
        <div className="notif-main">{body}</div>
      )}
      {fresh && <span className="notif-dot" role="img" aria-label={t("common.new")} />}
      {item.follow_request_id != null && <RequestActions requestId={item.follow_request_id} />}
    </li>
  );
}

// "Ya eres dueño de Café La Mesa en SpotMyBrew" / "No pudimos confirmar que Café La Mesa es tuyo". Lleva al lugar.
function ClaimRow({ item, fresh, onNavigate }: { item: AppNotification; fresh: boolean; onNavigate?: () => void }) {
  const t = useT();
  const subject = item.subject as ClaimSubject | null;
  if (!subject?.id || !subject.name) return null;
  const kind = kindOf(subject.kind);
  const ok = subject.status === "approved";
  return (
    <li className={fresh ? "notif fresh" : "notif"}>
      <Link href={cafeHref(subject)} className="notif-main" onClick={onNavigate}>
        <span className="notif-avatar">
          <span className="notif-claim-icon" style={{ ["--k" as string]: KIND[kind].color }} aria-hidden="true">
            <KindIcon kind={kind} size={20} width={2} />
          </span>
          <span className={ok ? "notif-kind-badge ok" : "notif-kind-badge no"} aria-hidden="true">
            {ok ? <Check size={11} width={3} /> : <Close size={11} width={3} />}
          </span>
        </span>
        <span className="notif-text">
          <span>{ok ? t("owner.claimed", { name: subject.name }) : t("owner.rejected", { name: subject.name })}</span>
          <span className="notif-meta">
            <time dateTime={item.created_at}>{timeAgo(item.created_at, t)}</time>
          </span>
        </span>
      </Link>
      {fresh && <span className="notif-dot" role="img" aria-label={t("common.new")} />}
    </li>
  );
}
