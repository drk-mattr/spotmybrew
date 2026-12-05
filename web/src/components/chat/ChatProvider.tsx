"use client";

import { usePathname } from "next/navigation";
import { createContext, useCallback, useContext, useEffect, useMemo, useRef, useState, useSyncExternalStore } from "react";
import { clientApi } from "@/lib/client";
import { getCableStatus, subscribeCable, subscribeCableStatus, type CableStatus } from "@/lib/chat/cable";
import type { CableEvent, ChatUser, Conversation, ConversationsPage, Folder, Message } from "@/lib/chat/types";
import { refreshUnreadMessages, setUnreadMessages } from "@/lib/chat/unread";

type List = { items: Conversation[]; next: string | null; loading: boolean; error: boolean; loaded: boolean };
const EMPTY: List = { items: [], next: null, loading: false, error: false, loaded: false };
const LIST_POLL_MS = 20_000;

type Typing = Record<number, { user: ChatUser; until: number }>;

type Chat = {
  me: ChatUser;
  lists: Record<Folder, List>;
  load: (folder: Folder, more?: boolean) => Promise<void>;
  upsert: (c: Conversation) => void;
  remove: (id: number) => void;
  find: (id: number) => Conversation | undefined;
  activeId: number | null;
  status: CableStatus;
  typing: Typing;
  // Eventos del socket para la conversación abierta.
  listen: (l: (e: CableEvent) => void) => () => void;
};

const ChatContext = createContext<Chat | null>(null);

export function useChat() {
  const c = useContext(ChatContext);
  if (!c) throw new Error("useChat() fuera de <ChatProvider>");
  return c;
}

const byRecent = (a: Conversation, b: Conversation) =>
  (Date.parse(b.last_message?.created_at ?? b.last_message_at ?? "") || 0) - (Date.parse(a.last_message?.created_at ?? a.last_message_at ?? "") || 0);

// Estado del chat para /mensajes: listas por carpeta, socket (Action Cable) y respaldo con polling.
export default function ChatProvider({ me, children }: { me: ChatUser; children: React.ReactNode }) {
  const pathname = usePathname();
  const match = pathname.match(/^\/mensajes\/(\d+)/);
  const activeId = match ? Number(match[1]) : null;
  const [lists, setLists] = useState<Record<Folder, List>>({ inbox: EMPTY, strangers: EMPTY });
  const [typing, setTyping] = useState<Typing>({});
  const status = useSyncExternalStore(subscribeCableStatus, getCableStatus, () => "idle" as CableStatus);
  const listeners = useRef(new Set<(e: CableEvent) => void>());
  const listsRef = useRef(lists);
  const activeRef = useRef(activeId);
  useEffect(() => {
    listsRef.current = lists;
    activeRef.current = activeId;
  });

  const find = useCallback((id: number) => listsRef.current.inbox.items.find((c) => c.id === id) ?? listsRef.current.strangers.items.find((c) => c.id === id), []);

  const upsert = useCallback((c: Conversation) => {
    setLists((prev) => {
      const folder: Folder = c.folder === "strangers" ? "strangers" : "inbox";
      const other: Folder = folder === "inbox" ? "strangers" : "inbox";
      const old = prev[folder].items.find((x) => x.id === c.id) ?? prev[other].items.find((x) => x.id === c.id);
      const merged = old ? { ...old, ...c, members: c.members?.length ? c.members : old.members } : c;
      return {
        ...prev,
        [folder]: { ...prev[folder], items: [merged, ...prev[folder].items.filter((x) => x.id !== c.id)].sort(byRecent) },
        [other]: { ...prev[other], items: prev[other].items.filter((x) => x.id !== c.id) },
      };
    });
  }, []);

  const remove = useCallback((id: number) => {
    setLists((prev) => ({
      inbox: { ...prev.inbox, items: prev.inbox.items.filter((x) => x.id !== id) },
      strangers: { ...prev.strangers, items: prev.strangers.items.filter((x) => x.id !== id) },
    }));
  }, []);

  const load = useCallback(async (folder: Folder, more = false) => {
    const cur = listsRef.current[folder];
    if (more && !cur.next) return;
    setLists((p) => ({ ...p, [folder]: { ...p[folder], loading: true, error: false } }));
    try {
      const qs = new URLSearchParams({ folder, ...(more && cur.next ? { cursor: cur.next } : {}) });
      const page = await clientApi<ConversationsPage>(`/conversations?${qs}`);
      const items = (page.items ?? []).map((c) => ({ ...c, folder: c.folder ?? folder }));
      setLists((p) => {
        const prev = p[folder];
        // Refrescar la primera página no tira lo que ya se había cargado más abajo con "más".
        const rest = prev.items.filter((x) => !items.some((i) => i.id === x.id));
        const all = more ? [...rest, ...items] : [...items, ...rest];
        const next = more || !prev.loaded || prev.items.length <= items.length ? page.next_cursor ?? null : prev.next;
        return { ...p, [folder]: { items: more ? all : all.sort(byRecent), next, loading: false, error: false, loaded: true } };
      });
    } catch {
      setLists((p) => ({ ...p, [folder]: { ...p[folder], loading: false, error: true, loaded: true } }));
    }
  }, []);

  // Primera carga de las dos carpetas (la de desconocidos para su badge si el API no da conteos).
  useEffect(() => {
    load("inbox");
    load("strangers");
    refreshUnreadMessages();
  }, [load]);

  // Socket: actualiza listas y pasa los eventos a la conversación abierta.
  useEffect(() => {
    return subscribeCable((e) => {
      if (e.type === "message") {
        const msg = (e as { message: Message }).message;
        const conv = (e as { conversation?: Conversation }).conversation;
        const known = find(msg.conversation_id);
        const mine = msg.user?.id === me.id;
        const open = activeRef.current === msg.conversation_id && document.visibilityState === "visible";
        if (conv) upsert({ ...conv, last_message: msg, unread_count: open || mine ? 0 : conv.unread_count ?? (known?.unread_count ?? 0) + 1 });
        else if (known) upsert({ ...known, last_message: msg, last_message_at: msg.created_at, unread_count: open || mine ? 0 : known.unread_count + 1 });
        else clientApi<Conversation | { conversation: Conversation }>(`/conversations/${msg.conversation_id}`).then((r) => upsert("conversation" in r ? r.conversation : r)).catch(() => {});
        setTyping((t) => (t[msg.conversation_id]?.user.id === msg.user?.id ? Object.fromEntries(Object.entries(t).filter(([k]) => Number(k) !== msg.conversation_id)) : t));
        if (!mine && !open) refreshUnreadMessages();
      } else if (e.type === "conversation") {
        const conv = (e as { conversation: Conversation }).conversation;
        if (conv?.id != null) upsert(conv);
      } else if (e.type === "conversation_removed") {
        remove((e as { conversation_id: number }).conversation_id);
      } else if (e.type === "typing") {
        const { conversation_id, user } = e as { conversation_id: number; user: ChatUser };
        if (user && user.id !== me.id) setTyping((t) => ({ ...t, [conversation_id]: { user, until: Date.now() + 6000 } }));
      }
      listeners.current.forEach((l) => l(e));
    });
  }, [find, upsert, remove, me.id]);

  // "Escribiendo…" se apaga solo.
  useEffect(() => {
    if (!Object.keys(typing).length) return;
    const id = setInterval(() => {
      const now = Date.now();
      setTyping((t) => {
        const next = Object.fromEntries(Object.entries(t).filter(([, v]) => v.until > now));
        return Object.keys(next).length === Object.keys(t).length ? t : next;
      });
    }, 1000);
    return () => clearInterval(id);
  }, [typing]);

  // Sin socket: polling de las listas (y del contador) mientras la pestaña está visible.
  useEffect(() => {
    if (status === "open") return;
    const id = setInterval(() => {
      if (document.visibilityState !== "visible") return;
      load("inbox");
      load("strangers");
      refreshUnreadMessages();
    }, LIST_POLL_MS);
    return () => clearInterval(id);
  }, [status, load]);

  // El contador global (header) sigue a las listas cuando ya cargaron.
  useEffect(() => {
    if (!lists.inbox.loaded || !lists.strangers.loaded) return;
    const count = (l: List) => l.items.filter((c) => c.unread_count > 0).length;
    if (!lists.inbox.next && !lists.strangers.next) setUnreadMessages({ inbox: count(lists.inbox), strangers: count(lists.strangers) });
  }, [lists]);

  const listen = useCallback((l: (e: CableEvent) => void) => {
    listeners.current.add(l);
    return () => {
      listeners.current.delete(l);
    };
  }, []);

  const value = useMemo<Chat>(() => ({ me, lists, load, upsert, remove, find, activeId, status, typing, listen }), [me, lists, load, upsert, remove, find, activeId, status, typing, listen]);
  return <ChatContext.Provider value={value}>{children}</ChatContext.Provider>;
}
