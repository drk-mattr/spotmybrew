"use client";

import Link from "next/link";
import { useRouter } from "next/navigation";
import { useState, useSyncExternalStore } from "react";
import { useT } from "@/i18n/client";
import { listTime, messagePreview, titleOf } from "@/lib/chat/format";
import type { ChatUser, Folder } from "@/lib/chat/types";
import { getUnreadMessages, subscribeUnreadMessages } from "@/lib/chat/unread";
import { Pencil } from "../Icons";
import { badgeText } from "../NotificationBell";
import ChatProvider, { useChat } from "./ChatProvider";
import ConvAvatar from "./ConvAvatar";
import NewConversation from "./NewConversation";
import { PaperPlane } from "./MessagesButton";
import s from "./Chat.module.css";

// /mensajes en escritorio: lista (pestañas Mensajes · Desconocidos) a la izquierda y el chat a la derecha.
// En móvil se ve una cosa a la vez: la lista en /mensajes y el chat en /mensajes/:id.
export default function ChatShell({ me, children }: { me: ChatUser; children: React.ReactNode }) {
  return (
    <ChatProvider me={me}>
      <Shell>{children}</Shell>
    </ChatProvider>
  );
}

function Shell({ children }: { children: React.ReactNode }) {
  const { activeId } = useChat();
  return (
    <main className={s.shell} data-open={activeId != null || undefined}>
      <ConversationList />
      <section className={s.pane}>{children}</section>
    </main>
  );
}

function ConversationList() {
  const t = useT();
  const router = useRouter();
  const { me, lists, load, activeId, typing } = useChat();
  const [folder, setFolder] = useState<Folder>("inbox");
  const [creating, setCreating] = useState(false);
  const counts = useSyncExternalStore(subscribeUnreadMessages, getUnreadMessages, () => null);
  const list = lists[folder];
  const badge = (f: Folder) => counts?.[f] ?? lists[f].items.filter((c) => c.unread_count > 0).length;

  return (
    <aside className={s.side} aria-label={t("chat.title")}>
      <div className={s.sideHead}>
        <h1 className={s.sideTitle}>{t("chat.title")}</h1>
        <button type="button" className={s.iconBtn} aria-label={t("chat.new")} title={t("chat.new")} onClick={() => setCreating(true)}>
          <Pencil size={18} />
        </button>
      </div>
      <div className={s.tabs} role="tablist" aria-label={t("chat.folders")}>
        {(["inbox", "strangers"] as Folder[]).map((f) => (
          <button key={f} type="button" role="tab" aria-selected={folder === f} onClick={() => setFolder(f)}>
            {t(f === "inbox" ? "chat.inbox" : "chat.strangers")}
            {badge(f) > 0 && <span className={s.tabBadge}>{badgeText(badge(f))}</span>}
          </button>
        ))}
      </div>
      {folder === "strangers" && <p className={s.folderNote}>{t("chat.strangersNote")}</p>}
      <div className={s.convs} role="tabpanel">
        {list.items.length === 0 ? (
          list.loading || !list.loaded ? (
            <p className={s.note}>{t("common.loading")}</p>
          ) : list.error ? (
            <div className={s.note}>
              <p>{t("chat.loadFailed")}</p>
              <button type="button" className="link-btn" onClick={() => load(folder)}>
                {t("common.retry")}
              </button>
            </div>
          ) : (
            <div className={s.emptyList}>
              <span className={s.emptyIcon} aria-hidden="true">
                <PaperPlane size={26} />
              </span>
              <p>{t(folder === "inbox" ? "chat.emptyInbox" : "chat.emptyStrangers")}</p>
              {folder === "inbox" && (
                <button type="button" className="link-btn" onClick={() => setCreating(true)}>
                  {t("chat.new")}
                </button>
              )}
            </div>
          )
        ) : (
          <ul className={s.convList}>
            {list.items.map((c) => {
              const unread = c.unread_count > 0;
              const who = typing[c.id];
              return (
                <li key={c.id}>
                  <Link href={`/mensajes/${c.id}`} className={s.conv} aria-current={activeId === c.id ? "page" : undefined} data-unread={unread || undefined}>
                    <ConvAvatar conv={c} meId={me.id} />
                    <span className={s.convMain}>
                      <span className={s.convTop}>
                        <b className={s.convTitle}>{titleOf(c, me.id, t)}</b>
                        {c.muted && <Muted />}
                        <time className={s.convTime} dateTime={c.last_message?.created_at ?? undefined}>
                          {listTime(c.last_message?.created_at ?? c.last_message_at, t)}
                        </time>
                      </span>
                      <span className={s.convPreview}>
                        {who ? <i>{t("chat.typingShort")}</i> : messagePreview(c.last_message, me.id, t, c.kind === "group") || <i>{t("chat.noMessages")}</i>}
                      </span>
                    </span>
                    {unread && (
                      <span className={s.unread} aria-label={t("chat.unreadCount", { count: c.unread_count })}>
                        {badgeText(c.unread_count)}
                      </span>
                    )}
                  </Link>
                </li>
              );
            })}
          </ul>
        )}
        {list.next && (
          <button type="button" className={s.more} disabled={list.loading} onClick={() => load(folder, true)}>
            {list.loading ? t("common.loading") : t("common.more")}
          </button>
        )}
      </div>
      {creating && (
        <NewConversation
          onClose={() => setCreating(false)}
          onCreated={(id) => {
            setCreating(false);
            router.push(`/mensajes/${id}`);
          }}
        />
      )}
    </aside>
  );
}

export const Muted = () => (
  <svg width={14} height={14} viewBox="0 0 24 24" fill="none" stroke="var(--muted)" strokeWidth={2} strokeLinecap="round" aria-hidden="true">
    <path d="M11 5 6 9H3v6h3l5 4z" />
    <path d="m22 9-6 6M16 9l6 6" />
  </svg>
);
