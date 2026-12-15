import type { Kind } from "@/lib/kinds";
import { cafeHref } from "@/lib/links";

// Contrato v11: @menciones a personas y lugares en comentarios, nota de la calificación y mensajes.
// `handle` es como se escribió (sin @, minúsculas); el resto dice a dónde lleva (nunca por id).
export type Mention =
  | { handle: string; type: "user"; username: string | null; display_name?: string | null }
  | { handle: string; type: "cafe"; id?: number; slug: string; name: string; kind?: Kind };

// GET /v1/mentions/suggestions?q=
export type MentionSuggestion =
  | { type: "user"; handle: string; username: string; display_name: string | null; avatar_url?: string | null }
  | { type: "cafe"; handle: string; slug: string; name: string; kind?: Kind; city_name?: string | null };

// Igual que el API: no cuenta pegado a letras (correos) y no termina en guion.
export const MENTION_RE = /(?<![\p{L}\p{N}_@.\-])@([a-z0-9](?:[a-z0-9_\-]*[a-z0-9_])?)/giu;

export function mentionHref(m: Mention): string | null {
  if (m.type === "user") return m.username ? `/u/${m.username}` : null;
  return cafeHref({ id: null, slug: m.slug });
}

// Partes del texto: cadenas sueltas y menciones resueltas (las que no están en `mentions` quedan como texto).
export function splitMentions(text: string, mentions: Mention[] | undefined): (string | { text: string; mention: Mention })[] {
  if (!mentions?.length) return [text];
  const byHandle = new Map(mentions.map((m) => [m.handle.toLowerCase(), m]));
  const parts: (string | { text: string; mention: Mention })[] = [];
  let last = 0;
  for (const match of text.matchAll(MENTION_RE)) {
    const mention = byHandle.get(match[1].toLowerCase());
    if (!mention) continue;
    if (match.index > last) parts.push(text.slice(last, match.index));
    parts.push({ text: match[0], mention });
    last = match.index + match[0].length;
  }
  if (last < text.length) parts.push(text.slice(last));
  return parts;
}

// "@caf" justo antes del cursor → { query: "caf", start } (start = posición de la @). Si no, null.
export function activeMention(text: string, caret: number): { query: string; start: number } | null {
  const before = text.slice(0, caret);
  const m = /(?:^|[^\p{L}\p{N}_@.\-])@([\p{L}\p{N}_\-]{0,40})$/u.exec(before);
  if (!m) return null;
  return { query: m[1], start: caret - m[1].length - 1 };
}

// Reemplaza "@caf" por "@cafe-imelda " y regresa el texto y dónde queda el cursor.
export function insertMention(text: string, start: number, caret: number, handle: string) {
  const insert = `@${handle} `;
  const after = text.slice(caret).replace(/^[\p{L}\p{N}_\-]*/u, "");
  const next = text.slice(0, start) + insert + after.replace(/^ /, "");
  return { text: next, caret: start + insert.length };
}
