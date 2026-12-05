import Avatar from "../Avatar";
import type { ChatUser, Conversation } from "@/lib/chat/types";
import { others } from "@/lib/chat/format";
import s from "./Chat.module.css";

// Avatar de una conversación: foto del grupo, dos avatares encimados (grupo sin foto) o el otro usuario.
export default function ConvAvatar({ conv, meId, size = 48 }: { conv: Conversation; meId: number; size?: number }) {
  if (conv.kind === "group") {
    if (conv.avatar_url) {
      return (
        <span className={s.groupPhoto} style={{ width: size, height: size }} aria-hidden="true">
          {/* eslint-disable-next-line @next/next/no-img-element */}
          <img src={conv.avatar_url} alt="" />
        </span>
      );
    }
    const [a, b] = others(conv, meId);
    const small = Math.round(size * 0.68);
    return (
      <span className={s.stack} style={{ width: size, height: size }} aria-hidden="true">
        {a && <Avatar user={a} size={small} />}
        {b ? <Avatar user={b} size={small} /> : <span className={s.stackMore} style={{ width: small, height: small }} />}
      </span>
    );
  }
  const other: ChatUser = others(conv, meId)[0] ?? { id: 0, username: null, display_name: conv.title, avatar_url: conv.avatar_url };
  return <Avatar user={{ ...other, avatar_url: other.avatar_url ?? conv.avatar_url ?? undefined }} size={size} />;
}
