import type { T } from "@/i18n/translate";
import type { ChatUser, Conversation, Message } from "./types";

export const handle = (u: ChatUser | null | undefined) => (u?.username ? `@${u.username}` : u?.display_name ?? null);
export const nameOf = (u: ChatUser | null | undefined, t: T) => u?.display_name || (u?.username ? `@${u.username}` : t("chat.deletedUser"));

// Los otros miembros (sin mí). En direct, `other_user` manda.
export const others = (c: Conversation, meId: number) => {
  const rest = (c.members ?? []).filter((m) => m.id !== meId);
  if (c.kind === "direct" && c.other_user && !rest.some((m) => m.id === c.other_user!.id)) return [c.other_user, ...rest];
  return rest;
};

// Título: en direct, el otro usuario (el API ya lo manda en `title`); en grupos, el nombre o los miembros.
export function titleOf(c: Conversation, meId: number, t: T) {
  if (c.title) return c.title;
  const rest = others(c, meId);
  if (c.kind === "direct") return nameOf(rest[0], t);
  const names = rest.slice(0, 3).map((u) => u.display_name || u.username || "");
  const extra = (c.members_count ?? c.members.length) - 1 - names.length;
  return extra > 0 ? t("chat.groupNamesMore", { names: names.join(", "), count: extra }) : names.join(", ") || t("chat.group");
}

// Texto corto de un mensaje para la lista de conversaciones.
export function messagePreview(m: Message | null | undefined, meId: number, t: T, isGroup = false): string {
  if (!m) return "";
  if (m.deleted) return t("chat.deleted");
  if (m.kind === "system") return m.body ?? "";
  let text: string;
  switch (m.kind) {
    case "photo":
      text = t("chat.preview.photo");
      break;
    case "video":
      text = t("chat.preview.video");
      break;
    case "checkin":
      text = m.body ? m.body : t("chat.preview.checkin");
      break;
    case "story_reply":
      text = m.body ? m.body : t("chat.preview.story");
      break;
    default:
      text = m.body ?? "";
  }
  if (m.user?.id === meId) return t("chat.preview.you", { text });
  if (isGroup && m.user) return `${m.user.display_name?.split(" ")[0] || m.user.username || ""}: ${text}`;
  return text;
}

export const clock = (d: Date | string, t: T) => new Date(d).toLocaleTimeString(t.intl, { hour: "numeric", minute: "2-digit" });

// Hora corta para la lista: hoy → 14:05; esta semana → "lun"; antes → "3 dic".
export function listTime(iso: string | null | undefined, t: T) {
  if (!iso) return "";
  const d = new Date(iso);
  const now = new Date();
  const sameDay = d.toDateString() === now.toDateString();
  if (sameDay) return clock(d, t);
  if (now.getTime() - d.getTime() < 6 * 86_400_000) return t.date(d, { weekday: "short" });
  return t.date(d, { day: "numeric", month: "short" });
}

export const checkinHref = (c: { id: number; cafe: { id: number } }) => `/cafeterias/${c.cafe.id}?checkin=${c.id}`;
