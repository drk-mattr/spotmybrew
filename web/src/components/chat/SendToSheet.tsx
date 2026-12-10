"use client";

import { useEffect, useState } from "react";
import { useT } from "@/i18n/client";
import { clientApi } from "@/lib/client";
import { titleOf } from "@/lib/chat/format";
import { MAX_BODY, type ChatUser, type Conversation, type ConversationsPage } from "@/lib/chat/types";
import { toast } from "../safety/Toaster";
import ConvAvatar from "./ConvAvatar";
import PeoplePicker, { PickRow } from "./PeoplePicker";
import Sheet from "./Sheet";
import s from "./Chat.module.css";

const MAX_TARGETS = 20;

export async function copyLink(path: string, t: ReturnType<typeof useT>) {
  const url = `${window.location.origin}${path}`;
  try {
    await navigator.clipboard.writeText(url);
    toast(t("share.linkCopied"));
  } catch {
    window.prompt(t("share.copyPrompt"), url);
  }
}

// "Enviar a…": conversaciones recientes + buscar personas (varias), mensaje opcional, y copiar el link.
export default function SendToSheet({ checkinId, path, meId, onClose }: { checkinId: number; path: string; meId: number; onClose: () => void }) {
  const t = useT();
  const [recent, setRecent] = useState<Conversation[] | null>(null);
  const [convIds, setConvIds] = useState<number[]>([]);
  const [people, setPeople] = useState<ChatUser[]>([]);
  const [body, setBody] = useState("");
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const total = convIds.length + people.length;

  useEffect(() => {
    clientApi<ConversationsPage>("/conversations?folder=inbox")
      .then((p) => setRecent((p.items ?? []).slice(0, 12)))
      .catch(() => setRecent([]));
  }, []);

  // Una persona elegida que ya tiene directo conmigo cuenta como esa conversación (sin duplicar).
  const directWith = (userId: number) => recent?.find((c) => c.kind === "direct" && c.members?.some((m) => m.id === userId));

  async function send() {
    setBusy(true);
    setError(null);
    try {
      const fromPeople = people.map((u) => directWith(u.id)?.id ?? null);
      const conversation_ids = [...new Set([...convIds, ...fromPeople.filter((x): x is number => x != null)])];
      // Por @usuario: los ids de usuario no salen del API hacia afuera.
      const usernames = people.filter((_, i) => fromPeople[i] == null).map((u) => u.username).filter((n): n is string => Boolean(n));
      await clientApi(`/checkins/${checkinId}/share`, { method: "POST", body: JSON.stringify({ usernames, conversation_ids, ...(body.trim() ? { body: body.trim() } : {}) }) });
      toast(t("chat.sent", { count: total }));
      onClose();
    } catch (e) {
      setError(e instanceof Error ? e.message : t("chat.sendFailed"));
      setBusy(false);
    }
  }

  const toggleConv = (id: number) => setConvIds((ids) => (ids.includes(id) ? ids.filter((x) => x !== id) : ids.length + people.length < MAX_TARGETS ? [...ids, id] : ids));

  return (
    <Sheet title={t("chat.sendTo")} onClose={onClose}>
      <div className={s.sheetBody}>
        <PeoplePicker selected={people} onChange={setPeople} exclude={[meId]} max={MAX_TARGETS - convIds.length} autoFocus={false}>
          {recent == null ? (
            <p className={s.note}>{t("common.loading")}</p>
          ) : recent.length === 0 ? (
            <p className={s.note}>{t("chat.searchHint")}</p>
          ) : (
            <>
              <h3 className={s.pickHead}>{t("chat.recent")}</h3>
              <ul role="listbox" aria-multiselectable="true" aria-label={t("chat.recent")}>
                {recent.map((c) => (
                  <li key={c.id}>
                    <PickRow on={convIds.includes(c.id)} onClick={() => toggleConv(c.id)}>
                      <ConvAvatar conv={c} meId={meId} size={40} />
                      <span className={s.pickMain}>
                        <b>{titleOf(c, meId, t)}</b>
                        {c.kind === "group" && <span>{t("chat.membersCount", { count: c.members_count ?? c.members.length })}</span>}
                      </span>
                    </PickRow>
                  </li>
                ))}
              </ul>
            </>
          )}
        </PeoplePicker>
      </div>
      <div className={s.shareFoot} style={{ marginTop: 12 }}>
        {total > 0 && (
          <label className="sr-only" htmlFor="share-body">
            {t("chat.addMessage")}
          </label>
        )}
        {total > 0 && <input id="share-body" className="input" style={{ height: 48, fontSize: 15 }} value={body} maxLength={MAX_BODY} onChange={(e) => setBody(e.target.value)} placeholder={t("chat.addMessage")} />}
        {error && <p className="error">{error}</p>}
        <div className={s.shareRow}>
          <button type="button" className="btn dark" onClick={() => copyLink(path, t)}>
            {t("share.copyLink")}
          </button>
          <button type="button" className="btn" disabled={!total || busy} onClick={send}>
            {busy ? t("chat.sending") : total ? t("chat.sendCount", { count: total }) : t("chat.send")}
          </button>
        </div>
      </div>
    </Sheet>
  );
}
