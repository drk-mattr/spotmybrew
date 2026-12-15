"use client";

import Link from "next/link";
import MentionField from "../MentionField";
import { useRouter } from "next/navigation";
import { useCallback, useEffect, useLayoutEffect, useRef, useState } from "react";
import { useT } from "@/i18n/client";
import type { T } from "@/i18n/translate";
import { clientApi } from "@/lib/client";
import { performCable } from "@/lib/chat/cable";
import { handle, others, titleOf } from "@/lib/chat/format";
import { MAX_BODY, type CableEvent, type Conversation, type Message, type MessagesPage } from "@/lib/chat/types";
import { refreshUnreadMessages, setUnreadMessages } from "@/lib/chat/unread";
import { Back, Camera } from "../Icons";
import { useAsk } from "../admin/useAsk";
import ReportDialog, { type ReportDialogHandle } from "../safety/ReportDialog";
import { toast } from "../safety/Toaster";
import { useChat } from "./ChatProvider";
import ChatInfo from "./ChatInfo";
import { Muted } from "./ChatShell";
import ConvAvatar from "./ConvAvatar";
import MessageItem from "./MessageItem";
import PhotoComposer from "./PhotoComposer";
import s from "./Chat.module.css";

const POLL_MS = 6000;
const TYPING_EVERY_MS = 3000;

const unwrap = (r: Conversation | { conversation: Conversation }) => ("conversation" in r && r.conversation ? r.conversation : (r as Conversation));
const realIds = (ms: Message[]) => ms.filter((m) => !m.pending && m.id > 0);

// Une mensajes por id (los nuevos reemplazan a los viejos) y los deja de más viejo a más nuevo.
function mergeMessages(cur: Message[], incoming: Message[]) {
  const map = new Map<number | string, Message>();
  for (const m of cur) map.set(m.client_id && m.pending ? m.client_id : m.id, m);
  for (const m of incoming) map.set(m.id, { ...map.get(m.id), ...m });
  return [...map.values()].sort((a, b) => {
    if (a.pending !== b.pending) return a.pending ? 1 : -1;
    return a.pending ? 0 : a.id - b.id;
  });
}

// Desde el API: el "último leído" del otro (direct) o de cada miembro.
function readMap(c: Conversation | null, meId: number): Record<number, number> {
  const out: Record<number, number> = {};
  if (!c) return out;
  for (const r of c.read_states ?? []) if (r.last_read_message_id != null) out[r.user_id] = r.last_read_message_id;
  const seen = c.seen_message_id ?? c.other_last_read_message_id;
  if (c.kind === "direct" && seen != null) {
    const other = others(c, meId)[0];
    if (other) out[other.id] = Math.max(out[other.id] ?? 0, seen);
  }
  return out;
}

export default function ChatPane({ id }: { id: number }) {
  const t = useT();
  const { me, find, upsert, remove, status, typing, listen } = useChat();
  const router = useRouter();
  const [conv, setConv] = useState<Conversation | null>(() => find(id) ?? null);
  const [gone, setGone] = useState<string | null>(null);
  const [msgs, setMsgs] = useState<Message[]>([]);
  const [before, setBefore] = useState<number | null>(null);
  const [loaded, setLoaded] = useState(false);
  const loadedRef = useRef(false);
  const [loadingOlder, setLoadingOlder] = useState(false);
  const [failed, setFailed] = useState(false);
  const [reads, setReads] = useState<Record<number, number>>(() => readMap(find(id) ?? null, me.id));
  const [text, setText] = useState("");
  const [photo, setPhoto] = useState<File | null>(null);
  const [infoOpen, setInfoOpen] = useState(false);
  const [reporting, setReporting] = useState<{ id: number; n: number } | null>(null);
  const [ask, confirmDialog] = useAsk();
  const report = useRef<ReportDialogHandle>(null);
  const scroller = useRef<HTMLDivElement>(null);
  const fileRef = useRef<HTMLInputElement>(null);
  const inputRef = useRef<HTMLTextAreaElement>(null);
  const lastTyping = useRef(0);
  const lastMarked = useRef(0);
  // Qué hacer con el scroll después de pintar: ir al fondo o conservar la posición (al cargar viejos).
  const scrollIntent = useRef<{ kind: "bottom" } | { kind: "keep"; fromBottom: number } | null>({ kind: "bottom" });

  const nearBottom = () => {
    const el = scroller.current;
    return !el || el.scrollHeight - el.scrollTop - el.clientHeight < 140;
  };

  const applyConv = useCallback(
    (c: Conversation) => {
      setConv((old) => (old ? { ...old, ...c, members: c.members?.length ? c.members : old.members } : c));
      setReads((r) => {
        const fromApi = readMap(c, me.id);
        const out = { ...r };
        for (const [k, v] of Object.entries(fromApi)) out[Number(k)] = Math.max(out[Number(k)] ?? 0, v);
        return out;
      });
      upsert(c);
    },
    [me.id, upsert],
  );

  const fetchConv = useCallback(async () => {
    try {
      applyConv(unwrap(await clientApi<Conversation | { conversation: Conversation }>(`/conversations/${id}`)));
    } catch (e) {
      setGone(e instanceof Error ? e.message : t("chat.unavailable"));
    }
  }, [id, applyConv, t]);

  const fetchLatest = useCallback(async () => {
    try {
      const page = await clientApi<MessagesPage>(`/conversations/${id}/messages`);
      const items = page.items ?? [];
      if (nearBottom()) scrollIntent.current = { kind: "bottom" };
      setMsgs((cur) => mergeMessages(cur, items));
      if (!loadedRef.current) setBefore(page.next_before ?? null);
      loadedRef.current = true;
      setLoaded(true);
      setFailed(false);
    } catch {
      setFailed(true);
      setLoaded(true);
    }
  }, [id]);

  // Al abrir: conversación + última página.
  useEffect(() => {
    const timer = setTimeout(() => {
      fetchConv();
      fetchLatest();
    }, 0);
    return () => clearTimeout(timer);
  }, [fetchConv, fetchLatest]);

  // Marcar como leído lo último que llegó (con la pestaña visible).
  const markRead = useCallback(() => {
    const last = realIds(msgs).at(-1);
    if (!last || last.id <= lastMarked.current || document.visibilityState !== "visible") return;
    lastMarked.current = last.id;
    clientApi<{ unread?: { inbox: number; strangers: number } } | undefined>(`/conversations/${id}/read`, { method: "POST", body: JSON.stringify({ message_id: last.id }) })
      .then((r) => (r?.unread ? setUnreadMessages(r.unread) : refreshUnreadMessages()))
      .catch(() => {});
    setConv((c) => {
      if (c && c.unread_count) upsert({ ...c, unread_count: 0 });
      return c && c.unread_count ? { ...c, unread_count: 0 } : c;
    });
  }, [msgs, id, upsert]);

  useEffect(() => {
    markRead();
    const onVisible = () => markRead();
    document.addEventListener("visibilitychange", onVisible);
    return () => document.removeEventListener("visibilitychange", onVisible);
  }, [markRead]);

  // Tiempo real: eventos de esta conversación.
  useEffect(
    () =>
      listen((e: CableEvent) => {
        if (e.type === "message") {
          const m = (e as { message: Message }).message;
          if (m.conversation_id !== id) return;
          if (nearBottom() || m.user?.id === me.id) scrollIntent.current = { kind: "bottom" };
          setMsgs((cur) => (cur.some((x) => x.id === m.id) ? cur.map((x) => (x.id === m.id ? { ...x, ...m } : x)) : mergeMessages(cur, [m])));
          if (m.user?.id) setReads((r) => ({ ...r, [m.user!.id]: Math.max(r[m.user!.id] ?? 0, m.id) }));
        } else if (e.type === "read") {
          const r = e as { conversation_id: number; user_id: number; message_id: number };
          if (r.conversation_id === id) setReads((x) => ({ ...x, [r.user_id]: Math.max(x[r.user_id] ?? 0, r.message_id) }));
        } else if (e.type === "conversation") {
          const c = (e as { conversation: Conversation }).conversation;
          if (c?.id === id) applyConv(c);
        } else if (e.type === "conversation_removed") {
          if ((e as { conversation_id: number }).conversation_id === id) router.replace("/mensajes");
        }
      }),
    [listen, id, me.id, applyConv, router],
  );

  // "Estoy viendo esta conversación" (el API no manda push de ella): al abrir, cada 60 s y null al salir.
  useEffect(() => {
    if (status !== "open") return;
    const say = () => performCable("viewing", { conversation_id: document.visibilityState === "visible" ? id : null });
    say();
    const timer = setInterval(say, 60_000);
    document.addEventListener("visibilitychange", say);
    return () => {
      clearInterval(timer);
      document.removeEventListener("visibilitychange", say);
      performCable("viewing", { conversation_id: null });
    };
  }, [status, id]);

  // Respaldo sin socket: polling de mensajes (y de la conversación, para "Visto", cada 3 vueltas).
  useEffect(() => {
    if (status === "open") return;
    let n = 0;
    const timer = setInterval(() => {
      if (document.visibilityState !== "visible") return;
      fetchLatest();
      if (++n % 3 === 0) fetchConv();
    }, POLL_MS);
    return () => clearInterval(timer);
  }, [status, fetchLatest, fetchConv]);

  // Al reconectar el socket, ponerse al día.
  const prevStatus = useRef(status);
  useEffect(() => {
    if (status === "open" && prevStatus.current !== "open" && loaded) {
      fetchLatest();
      fetchConv();
    }
    prevStatus.current = status;
  }, [status, loaded, fetchLatest, fetchConv]);

  // Pegado al fondo mientras no subas: si algo crece después (fotos que terminan de cargar), se sigue abajo.
  const stick = useRef(true);
  const hasMsgs = msgs.length > 0;
  const listRef = useRef<HTMLOListElement>(null);
  useEffect(() => {
    const el = scroller.current;
    const list = listRef.current;
    if (!el || !list) return;
    const onScroll = () => (stick.current = el.scrollHeight - el.scrollTop - el.clientHeight < 80);
    el.addEventListener("scroll", onScroll, { passive: true });
    const ro = new ResizeObserver(() => {
      if (stick.current) el.scrollTop = el.scrollHeight;
    });
    ro.observe(list);
    return () => {
      el.removeEventListener("scroll", onScroll);
      ro.disconnect();
    };
  }, [loaded, hasMsgs]);

  useLayoutEffect(() => {
    const el = scroller.current;
    const intent = scrollIntent.current;
    if (!el || !intent) return;
    if (intent.kind === "bottom") {
      el.scrollTop = el.scrollHeight;
      stick.current = true;
    }
    else el.scrollTop = el.scrollHeight - intent.fromBottom;
    scrollIntent.current = null;
  }, [msgs]);

  async function loadOlder() {
    if (!before || loadingOlder) return;
    setLoadingOlder(true);
    try {
      const page = await clientApi<MessagesPage>(`/conversations/${id}/messages?before=${before}`);
      const el = scroller.current;
      if (el) scrollIntent.current = { kind: "keep", fromBottom: el.scrollHeight - el.scrollTop };
      setMsgs((cur) => mergeMessages(cur, page.items ?? []));
      setBefore(page.next_before ?? null);
    } catch {
      toast(t("chat.loadFailed"));
    } finally {
      setLoadingOlder(false);
    }
  }

  // Cargar más viejos al llegar arriba.
  const topRef = useRef<HTMLDivElement>(null);
  useEffect(() => {
    const el = topRef.current;
    if (!el || !before) return;
    const io = new IntersectionObserver((entries) => entries[0].isIntersecting && loadOlder(), { root: scroller.current, rootMargin: "200px 0px 0px 0px" });
    io.observe(el);
    return () => io.disconnect();
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [before, loaded]);

  async function post(payload: Record<string, unknown>, optimistic?: Partial<Message>) {
    const clientId = `c${Date.now()}${Math.random().toString(36).slice(2, 6)}`;
    if (optimistic) {
      scrollIntent.current = { kind: "bottom" };
      setMsgs((cur) => [
        ...cur,
        { id: -Date.now(), conversation_id: id, kind: "text", body: null, user: me, created_at: new Date().toISOString(), ...optimistic, pending: true, client_id: clientId },
      ]);
    }
    try {
      const res = await clientApi<Message | { message: Message }>(`/conversations/${id}/messages`, { method: "POST", body: JSON.stringify(payload) });
      const m = "message" in res && res.message ? res.message : (res as Message);
      scrollIntent.current = { kind: "bottom" };
      setMsgs((cur) => mergeMessages(cur.filter((x) => x.client_id !== clientId), [m]));
      lastMarked.current = Math.max(lastMarked.current, m.id);
      // Contestar en "Desconocidos" la mueve a la bandeja.
      setConv((c) => {
        if (!c) return c;
        const next: Conversation = { ...c, last_message: m, last_message_at: m.created_at, folder: "inbox", unread_count: 0 };
        upsert(next);
        return next;
      });
    } catch (e) {
      if (optimistic) setMsgs((cur) => cur.map((x) => (x.client_id === clientId ? { ...x, pending: false, failed: true } : x)));
      toast(e instanceof Error ? e.message : t("chat.sendFailed"));
      throw e;
    }
  }

  function sendText() {
    const body = text.trim();
    if (!body) return;
    setText("");
    post({ body }, { kind: "text", body }).catch(() => {});
    inputRef.current?.focus();
  }

  function retry(m: Message) {
    setMsgs((cur) => cur.filter((x) => x.client_id !== m.client_id));
    if (m.body) post({ body: m.body }, { kind: "text", body: m.body }).catch(() => {});
  }

  function onType(value: string) {
    setText(value);
    const now = Date.now();
    if (value && now - lastTyping.current > TYPING_EVERY_MS) {
      lastTyping.current = now;
      performCable("typing", { conversation_id: id });
    }
  }

  function deleteMessage(m: Message) {
    ask({
      title: t("chat.deleteTitle"),
      lead: t("chat.deleteLead"),
      action: t("chat.delete"),
      run: async () => {
        await clientApi(`/messages/${m.id}`, { method: "DELETE" });
        setMsgs((cur) => cur.map((x) => (x.id === m.id ? { ...x, deleted: true, body: null, photo_url: null, video_url: null, checkin: null } : x)));
      },
    });
  }

  useEffect(() => {
    if (reporting) report.current?.open();
  }, [reporting]);

  function pickPhoto(file: File | null | undefined) {
    if (!file) return;
    if (!file.type.startsWith("image/") && !/\.(heic|heif)$/i.test(file.name)) return toast(t("photos.badType"));
    if (file.size > 25_000_000) return toast(t("photos.tooBig"));
    setPhoto(file);
  }

  async function accept() {
    try {
      applyConv(unwrap(await clientApi<Conversation | { conversation: Conversation }>(`/conversations/${id}`, { method: "PATCH", body: JSON.stringify({ folder: "inbox" }) })));
      setConv((c) => (c ? { ...c, folder: "inbox" } : c));
      toast(t("chat.accepted"));
    } catch (e) {
      toast(e instanceof Error ? e.message : t("common.tryAgain"));
    }
  }

  if (gone && !conv) {
    return (
      <div className={s.paneEmpty}>
        <p>{gone}</p>
        <Link href="/mensajes" className="link-btn">
          {t("chat.backToList")}
        </Link>
      </div>
    );
  }

  const isGroup = conv?.kind === "group";
  const other = conv && !isGroup ? others(conv, me.id)[0] : null;
  const title = conv ? titleOf(conv, me.id, t) : "";
  const who = typing[id];
  const mineIds = realIds(msgs).filter((m) => m.user?.id === me.id && !m.deleted);
  const lastMine = mineIds.at(-1);
  const lastAny = realIds(msgs).at(-1);
  // "Visto" (direct): el otro leyó hasta mi último mensaje y no hay nada suyo después.
  const seen = Boolean(other && lastMine && lastAny?.id === lastMine.id && (reads[other.id] ?? 0) >= lastMine.id);
  const subtitle = who
    ? t("chat.typing", { name: handle(who.user) ?? "" })
    : isGroup
      ? t("chat.membersCount", { count: conv?.members_count ?? conv?.members.length ?? 0 })
      : other?.username
        ? `@${other.username}`
        : "";

  return (
    <div className={s.chat}>
      <header className={s.chatHead}>
        <Link href="/mensajes" className={`${s.iconBtn} ${s.backBtn}`} aria-label={t("chat.backToList")}>
          <Back />
        </Link>
        {conv && (
          <button type="button" className={s.chatWho} onClick={() => setInfoOpen(true)} aria-label={t("chat.infoFor", { name: title })}>
            <ConvAvatar conv={conv} meId={me.id} size={40} />
            <span className={s.chatWhoText}>
              <b>
                {title}
                {conv.muted && <Muted />}
              </b>
              <span className={who ? s.typingText : undefined} aria-live="polite">
                {subtitle}
              </span>
            </span>
          </button>
        )}
        <button type="button" className={s.iconBtn} aria-label={t("chat.info")} onClick={() => setInfoOpen(true)} disabled={!conv}>
          <InfoIcon />
        </button>
      </header>

      {conv?.folder === "strangers" && (
        <div className={s.strangerBar} role="note">
          <p>{isGroup ? t("chat.strangerGroup") : t("chat.strangerDirect", { name: handle(other) ?? title })}</p>
          <div>
            <button type="button" className={s.smallBtn} onClick={accept}>
              {t("chat.accept")}
            </button>
            <button type="button" className={`${s.smallBtn} ${s.ghost}`} onClick={() => setInfoOpen(true)}>
              {t("chat.blockOrReport")}
            </button>
          </div>
        </div>
      )}

      <div className={s.scroller} ref={scroller}>
        <div ref={topRef} />
        {before && (
          <button type="button" className={s.older} onClick={loadOlder} disabled={loadingOlder}>
            {loadingOlder ? t("common.loading") : t("chat.older")}
          </button>
        )}
        {!loaded ? (
          <p className={s.note}>{t("common.loading")}</p>
        ) : failed && msgs.length === 0 ? (
          <div className={s.note}>
            <p>{t("chat.loadFailed")}</p>
            <button type="button" className="link-btn" onClick={fetchLatest}>
              {t("common.retry")}
            </button>
          </div>
        ) : msgs.length === 0 ? (
          <p className={s.note}>{t("chat.sayHi")}</p>
        ) : (
          <ol className={s.messages} ref={listRef}>
            {msgs.map((m, i) => {
              const prev = msgs[i - 1];
              const next = msgs[i + 1];
              const newDay = !prev || new Date(prev.created_at).toDateString() !== new Date(m.created_at).toDateString();
              const sameAsPrev = !newDay && prev && prev.kind !== "system" && prev.user?.id === m.user?.id;
              const sameAsNext = next && next.kind !== "system" && next.user?.id === m.user?.id && new Date(next.created_at).toDateString() === new Date(m.created_at).toDateString();
              return (
                <li key={m.client_id && m.pending ? m.client_id : m.id} className={s.msgLi}>
                  {newDay && <div className={s.day}>{dayTitle(m.created_at, t)}</div>}
                  <MessageItem
                    m={m}
                    meId={me.id}
                    group={isGroup}
                    first={!sameAsPrev}
                    last={!sameAsNext}
                    onDelete={deleteMessage}
                    onReport={(x) => setReporting({ id: x.id, n: Date.now() })}
                    onRetry={retry}
                  />
                  {seen && m.id === lastMine?.id && <span className={s.seen}>{t("chat.seen")}</span>}
                </li>
              );
            })}
          </ol>
        )}
        {who && (
          <div className={s.typingBubble} aria-hidden="true">
            <span />
            <span />
            <span />
          </div>
        )}
      </div>

      <form
        className={s.composer}
        onSubmit={(e) => {
          e.preventDefault();
          sendText();
        }}
        onDragOver={(e) => e.dataTransfer.types.includes("Files") && e.preventDefault()}
        onDrop={(e) => {
          e.preventDefault();
          pickPhoto(e.dataTransfer.files?.[0]);
        }}
      >
        <button type="button" className={s.iconBtn} aria-label={t("chat.sendPhoto")} title={t("chat.sendPhoto")} onClick={() => fileRef.current?.click()} disabled={!conv}>
          <Camera />
        </button>
        <input
          ref={fileRef}
          type="file"
          accept="image/*,.heic,.heif"
          hidden
          onChange={(e) => {
            pickPhoto(e.target.files?.[0]);
            e.target.value = "";
          }}
        />
        <label className={s.inputWrap}>
          <span className="sr-only">{t("chat.placeholder")}</span>
          <MentionField
            inputRef={inputRef}
            rows={1}
            value={text}
            maxLength={MAX_BODY}
            placeholder={t("chat.placeholder")}
            onValueChange={onType}
            onKeyDown={(e) => {
              if (e.key === "Enter" && !e.shiftKey && !e.nativeEvent.isComposing) {
                e.preventDefault();
                sendText();
              }
            }}
            onPaste={(e) => {
              const f = [...e.clipboardData.files].find((x) => x.type.startsWith("image/"));
              if (f) {
                e.preventDefault();
                pickPhoto(f);
              }
            }}
          />
        </label>
        <button className={s.sendBtn} disabled={!text.trim() || !conv} aria-label={t("chat.send")}>
          <SendIcon />
        </button>
      </form>

      {photo && (
        <PhotoComposer
          file={photo}
          onClose={() => setPhoto(null)}
          onSend={async (signedId) => {
            await post({ photo: signedId });
          }}
        />
      )}
      {infoOpen && conv && (
        <ChatInfo
          conv={conv}
          onClose={() => setInfoOpen(false)}
          onChange={applyConv}
          onLeft={() => {
            remove(id);
            setInfoOpen(false);
          }}
        />
      )}
      {reporting && <ReportDialog key={reporting.id} ref={report} target={{ type: "message", id: reporting.id }} />}
      {confirmDialog}
    </div>
  );
}

function dayTitle(iso: string, t: T) {
  const d = new Date(iso);
  const now = new Date();
  const start = (x: Date) => new Date(x.getFullYear(), x.getMonth(), x.getDate()).getTime();
  const days = Math.round((start(now) - start(d)) / 86_400_000);
  if (days <= 0) return t("time.today");
  if (days === 1) return t("time.yesterday");
  return t.date(d, { weekday: "long", day: "numeric", month: "long", ...(d.getFullYear() !== now.getFullYear() ? { year: "numeric" } : {}) });
}

const InfoIcon = () => (
  <svg width={20} height={20} viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth={2} strokeLinecap="round" aria-hidden="true">
    <circle cx="12" cy="12" r="9" />
    <path d="M12 11v6M12 7.5v.01" />
  </svg>
);

const SendIcon = () => (
  <svg width={20} height={20} viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth={2.4} strokeLinecap="round" strokeLinejoin="round" aria-hidden="true">
    <path d="M12 19V5M5 12l7-7 7 7" />
  </svg>
);
