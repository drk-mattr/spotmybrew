"use client";

import Link from "next/link";
import MentionText from "../MentionText";
import { useRef, useState } from "react";
import { useT } from "@/i18n/client";
import { rating } from "@/lib/format";
import { checkinHref, clock, nameOf } from "@/lib/chat/format";
import type { Message } from "@/lib/chat/types";
import type { Checkin } from "@/lib/types";
import Avatar from "../Avatar";
import Lightbox from "../Lightbox";
import { Dots } from "../safety/CheckinMenu";
import { toast } from "../safety/Toaster";
import { useDismiss } from "../safety/useDismiss";
import menu from "../safety/Safety.module.css";
import s from "./Chat.module.css";

type Props = {
  m: Message;
  meId: number;
  group: boolean;
  // Primero / último de una racha del mismo autor (para nombre, avatar y esquinas).
  first: boolean;
  last: boolean;
  onDelete: (m: Message) => void;
  onReport: (m: Message) => void;
  onRetry: (m: Message) => void;
};

// Un mensaje: burbuja (texto, foto, video, post compartido, respuesta a story) o aviso del sistema.
export default function MessageItem({ m, meId, group, first, last, onDelete, onReport, onRetry }: Props) {
  const t = useT();
  const [zoom, setZoom] = useState(false);
  if (m.kind === "system") return <p className={s.system}>{m.body}</p>;

  const mine = m.user?.id === meId;
  const time = clock(m.created_at, t);
  let content: React.ReactNode;
  let bare = false; // sin fondo de burbuja (fotos, tarjetas)

  if (m.deleted) {
    content = <i className={s.deletedText}>{m.user ? t("chat.deleted") : t("chat.deletedByUser")}</i>;
  } else if (m.kind === "photo" && m.photo_url) {
    bare = true;
    content = (
      <>
        <button type="button" className={s.photoBtn} onClick={() => setZoom(true)} aria-label={t("chat.openPhoto")}>
          {/* eslint-disable-next-line @next/next/no-img-element */}
          <img src={m.photo_url} alt="" loading="lazy" />
        </button>
        {zoom && <Lightbox photos={[{ src: m.photo_url, alt: t("chat.photoFrom", { name: nameOf(m.user, t) }) }]} index={0} onIndex={() => {}} onClose={() => setZoom(false)} />}
        {m.body && <span className={s.caption}><MentionText text={m.body} mentions={m.mentions} /></span>}
      </>
    );
  } else if (m.kind === "video" && m.video_url) {
    bare = true;
    content = <video className={s.video} src={m.video_url} poster={m.poster_url ?? undefined} controls preload="none" playsInline />;
  } else if (m.kind === "checkin") {
    bare = true;
    content = (
      <>
        {m.checkin ? <SharedCheckin c={m.checkin} /> : <span className={s.goneCard}>{m.checkin_unavailable ? t("chat.checkinUnavailable") : t("chat.checkinGone")}</span>}
        {m.body && <span className={s.bubbleText}><MentionText text={m.body} mentions={m.mentions} /></span>}
      </>
    );
  } else if (m.kind === "story_reply") {
    const thumb = m.story ? (m.story.media_type === "video" ? m.story.poster_url : m.story.media_url ?? m.story.poster_url) : null;
    content = (
      <>
        <span className={s.storyReply}>
          {thumb && (
            // eslint-disable-next-line @next/next/no-img-element
            <img src={thumb} alt="" />
          )}
          <span>{mine ? t("chat.youRepliedStory") : t("chat.repliedStory")}</span>
        </span>
        {m.body && <span className={s.bubbleText}><MentionText text={m.body} mentions={m.mentions} /></span>}
      </>
    );
  } else {
    content = <span className={s.bubbleText}>{m.body && <MentionText text={m.body} mentions={m.mentions} />}</span>;
  }

  return (
    <div className={s.msg} data-mine={mine || undefined} data-first={first || undefined} data-last={last || undefined}>
      {group && !mine && (
        <span className={s.msgAvatar} aria-hidden="true">
          {last && m.user && <Avatar user={{ ...m.user, avatar_url: m.user.avatar_url ?? undefined }} size={28} />}
        </span>
      )}
      <div className={s.msgCol}>
        {group && !mine && first && <span className={s.sender}>{nameOf(m.user, t)}</span>}
        <div className={s.msgRow}>
          <div className={bare && !m.deleted ? `${s.bubble} ${s.bare}` : s.bubble} title={time} data-pending={m.pending || undefined}>
            <span className="sr-only">{mine ? t("chat.you") : nameOf(m.user, t)}: </span>
            {content}
          </div>
          {!m.pending && !m.failed && m.id > 0 && !m.deleted && <MessageMenu m={m} mine={mine} onDelete={onDelete} onReport={onReport} />}
        </div>
        {m.failed ? (
          <button type="button" className={s.failed} onClick={() => onRetry(m)}>
            {t("chat.notSent")}
          </button>
        ) : (
          last && <span className={s.time}>{m.pending ? t("chat.sending") : time}</span>
        )}
      </div>
    </div>
  );
}

function MessageMenu({ m, mine, onDelete, onReport }: { m: Message; mine: boolean; onDelete: (m: Message) => void; onReport: (m: Message) => void }) {
  const t = useT();
  const ref = useRef<HTMLDetailsElement>(null);
  useDismiss(ref);
  const close = () => ref.current && (ref.current.open = false);
  const copyText = m.body ?? (m.checkin ? `${window.location.origin}${checkinHref(m.checkin)}` : null);
  return (
    <details className={`${menu.menu} ${s.msgMenu}`} ref={ref}>
      <summary aria-label={t("chat.messageMenu")}>
        <Dots />
      </summary>
      <div className={`${menu.pop} ${mine ? s.popMine : s.popTheirs}`} onClick={close}>
        {copyText && (
          <button
            type="button"
            onClick={() =>
              navigator.clipboard
                .writeText(copyText)
                .then(() => toast(t("chat.copied")))
                .catch(() => {})
            }
          >
            {t("chat.copy")}
          </button>
        )}
        {mine ? (
          <button type="button" className={menu.danger} onClick={() => onDelete(m)}>
            {t("chat.delete")}
          </button>
        ) : (
          <button type="button" className={menu.danger} onClick={() => onReport(m)}>
            {t("chat.report")}
          </button>
        )}
      </div>
    </details>
  );
}

// Tarjeta de un post compartido: abre la calificación.
export function SharedCheckin({ c }: { c: Checkin }) {
  const t = useT();
  return (
    <Link href={checkinHref(c)} className={s.card}>
      {c.photo_url && (
        // eslint-disable-next-line @next/next/no-img-element
        <img className={s.cardPhoto} src={c.photo_url} alt="" loading="lazy" />
      )}
      <span className={s.cardBody}>
        <span className={s.cardWho}>
          <Avatar user={c.user} size={22} />
          <b>{c.user.username ? `@${c.user.username}` : c.user.display_name}</b>
        </span>
        <span className={s.cardPlace}>
          <b>{c.cafe.name}</b>
          <span className={s.cardRate}>★ {rating(c.rating)}</span>
        </span>
        {(c.drink || c.note) && <span className={s.cardNote}>{[c.drink, c.note].filter(Boolean).join(" · ")}</span>}
        <span className={s.cardCta}>{t("chat.seePost")}</span>
      </span>
    </Link>
  );
}
