"use client";

import { useState } from "react";
import { useT } from "@/i18n/client";
import { clientApi } from "@/lib/client";
import { MAX_GROUP, MAX_TITLE, type ChatUser, type Conversation } from "@/lib/chat/types";
import { useChat } from "./ChatProvider";
import PeoplePicker from "./PeoplePicker";
import Sheet from "./Sheet";
import s from "./Chat.module.css";

// Nueva conversación: una persona = directo (si ya existe, se abre esa); varias = grupo con nombre.
export default function NewConversation({ onClose, onCreated }: { onClose: () => void; onCreated: (id: number) => void }) {
  const t = useT();
  const { me, upsert } = useChat();
  const [selected, setSelected] = useState<ChatUser[]>([]);
  const [title, setTitle] = useState("");
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const group = selected.length > 1;

  async function create() {
    setBusy(true);
    setError(null);
    try {
      const res = await clientApi<Conversation | { conversation: Conversation }>("/conversations", {
        method: "POST",
        body: JSON.stringify({ usernames: selected.map((u) => u.username).filter(Boolean), ...(group ? { title: title.trim() } : {}) }),
      });
      const conv = "conversation" in res && res.conversation ? res.conversation : (res as Conversation);
      if (conv.members) upsert(conv);
      onCreated(conv.id);
    } catch (e) {
      setError(e instanceof Error ? e.message : t("common.tryAgain"));
      setBusy(false);
    }
  }

  return (
    <Sheet title={t("chat.new")} onClose={onClose}>
      <form
        className={s.sheetBody}
        onSubmit={(e) => {
          e.preventDefault();
          if (selected.length && (!group || title.trim())) create();
        }}
      >
        <PeoplePicker selected={selected} onChange={setSelected} exclude={[me.id]} max={MAX_GROUP - 1} />
        {group && (
          <label className="field">
            {t("chat.groupName")}
            <input className="input" value={title} maxLength={MAX_TITLE} required onChange={(e) => setTitle(e.target.value)} placeholder={t("chat.groupNamePlaceholder")} />
          </label>
        )}
        {error && <p className="error">{error}</p>}
        <button className="btn" disabled={!selected.length || (group && !title.trim()) || busy}>
          {busy ? t("chat.creating") : group ? t("chat.createGroup", { count: selected.length + 1 }) : t("chat.startChat")}
        </button>
      </form>
    </Sheet>
  );
}
