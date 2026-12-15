import type { Mention } from "@/lib/mentions";
import type { Checkin } from "@/lib/types";

// Chat (contrato v7 §2). Formas tolerantes: el API puede no mandar algún campo todavía.
export type ChatUser = { id: number; username: string | null; display_name: string | null; avatar_url?: string | null; role?: "admin" | "member" };

export type Folder = "inbox" | "strangers";
export type MessageKind = "text" | "photo" | "video" | "checkin" | "story_reply" | "system";

// Resumen de una story (null si ya expiró).
export type StorySummary = { id: number; user_id?: number; media_type?: "photo" | "video"; media_url?: string | null; poster_url?: string | null; expires_at?: string | null; user?: ChatUser | null };

export type Message = {
  id: number;
  conversation_id: number;
  kind: MessageKind | (string & {});
  body: string | null;
  // Contrato v11: @menciones del texto.
  mentions?: Mention[];
  photo_url?: string | null;
  video_url?: string | null;
  poster_url?: string | null;
  checkin?: Checkin | null;
  // Contrato v10: la calificación compartida es de una cuenta privada que no sigues (o hay bloqueo).
  checkin_unavailable?: boolean;
  story?: StorySummary | null;
  user: ChatUser | null;
  created_at: string;
  deleted?: boolean;
  duration_ms?: number | null;
  system?: { event: string; target?: ChatUser | null } | null;
  // Solo en el cliente: mensaje que se está mandando (aún sin id del API) o que falló.
  pending?: boolean;
  failed?: boolean;
  client_id?: string;
};

export type Conversation = {
  id: number;
  kind: "direct" | "group";
  title: string | null;
  avatar_url?: string | null;
  // En la lista: hasta 5 miembros SIN ti; en GET/POST/PATCH de una conversación: todos, contigo.
  members: ChatUser[];
  // Direct: el otro usuario (null si borró su cuenta).
  other_user?: ChatUser | null;
  members_count?: number;
  last_message: Message | null;
  unread_count: number;
  folder: Folder;
  muted?: boolean;
  role?: "admin" | "member";
  last_message_at?: string | null;
  // Direct: el último mensaje que leyó el otro (para "Visto").
  seen_message_id?: number | null;
  // Tolerancia por si el API manda otras formas.
  read_states?: { user_id: number; last_read_message_id: number | null }[];
  other_last_read_message_id?: number | null;
  created_by_id?: number | null;
};

export type ConversationsPage = { items: Conversation[]; next_cursor?: string | null };
export type MessagesPage = { items: Message[]; next_before?: number | null };
export type UnreadCounts = { inbox: number; strangers: number };

// Eventos del UserChannel.
export type CableEvent =
  | { type: "message"; message: Message; conversation?: Conversation }
  | { type: "read"; conversation_id: number; user_id: number; message_id: number }
  | { type: "conversation"; conversation: Conversation }
  | { type: "typing"; conversation_id: number; user: ChatUser }
  | { type: "conversation_removed"; conversation_id: number }
  | { type: string; [k: string]: unknown };

export const MAX_GROUP = 50;
export const MAX_BODY = 2000;
export const MAX_TITLE = 60;
