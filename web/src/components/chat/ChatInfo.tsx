"use client";

import Link from "next/link";
import { useRef, useState } from "react";
import { useRouter } from "next/navigation";
import { useT } from "@/i18n/client";
import { clientApi, prepareAvatar, uploadPhoto } from "@/lib/client";
import { handle, nameOf, others, titleOf } from "@/lib/chat/format";
import { MAX_GROUP, MAX_TITLE, type ChatUser, type Conversation } from "@/lib/chat/types";
import Avatar from "../Avatar";
import { useAsk } from "../admin/useAsk";
import ReportDialog, { type ReportDialogHandle } from "../safety/ReportDialog";
import { toast } from "../safety/Toaster";
import { useChat } from "./ChatProvider";
import ConvAvatar from "./ConvAvatar";
import PeoplePicker from "./PeoplePicker";
import Sheet from "./Sheet";
import s from "./Chat.module.css";

const unwrap = (r: Conversation | { conversation: Conversation } | undefined | null) => (r && "conversation" in r && r.conversation ? r.conversation : (r as Conversation | null));

// Info del chat: miembros, nombre y foto del grupo, agregar/quitar (admin), silenciar, salir, bloquear/reportar.
export default function ChatInfo({ conv, onClose, onChange, onLeft }: { conv: Conversation; onClose: () => void; onChange: (c: Conversation) => void; onLeft: () => void }) {
  const t = useT();
  const router = useRouter();
  const { me } = useChat();
  const [ask, confirmDialog] = useAsk();
  const report = useRef<ReportDialogHandle>(null);
  const photoRef = useRef<HTMLInputElement>(null);
  const [title, setTitle] = useState(conv.title ?? "");
  const [adding, setAdding] = useState<ChatUser[] | null>(null);
  const [busy, setBusy] = useState<string | null>(null);
  const [blocked, setBlocked] = useState(false);
  const isGroup = conv.kind === "group";
  const admin = conv.role === "admin";
  const other = !isGroup ? others(conv, me.id)[0] : null;
  const members = conv.members ?? [];
  const count = conv.members_count ?? members.length;

  async function patch(body: Record<string, unknown>, key: string, done?: string) {
    setBusy(key);
    try {
      const res = unwrap(await clientApi<Conversation | { conversation: Conversation }>(`/conversations/${conv.id}`, { method: "PATCH", body: JSON.stringify(body) }));
      onChange(res?.id ? res : { ...conv, ...(body as Partial<Conversation>) });
      if (done) toast(done);
    } catch (e) {
      toast(e instanceof Error ? e.message : t("common.tryAgain"));
    } finally {
      setBusy(null);
    }
  }

  async function changePhoto(file: File | undefined) {
    if (!file) return;
    setBusy("avatar");
    try {
      const signedId = await uploadPhoto(file, undefined, prepareAvatar, t);
      await patch({ avatar: signedId }, "avatar", t("chat.photoChanged"));
    } catch (e) {
      toast(e instanceof Error ? e.message : t("common.tryAgain"));
      setBusy(null);
    }
  }

  async function addMembers() {
    if (!adding?.length) return;
    setBusy("add");
    try {
      const res = unwrap(await clientApi<Conversation | { conversation: Conversation }>(`/conversations/${conv.id}/members`, { method: "POST", body: JSON.stringify({ usernames: adding.map((u) => u.username).filter(Boolean) }) }));
      onChange(res?.id ? res : { ...conv, members: [...members, ...adding], members_count: count + adding.length });
      setAdding(null);
      toast(t("chat.membersAdded", { count: adding.length }));
    } catch (e) {
      toast(e instanceof Error ? e.message : t("common.tryAgain"));
    } finally {
      setBusy(null);
    }
  }

  function removeMember(u: ChatUser) {
    if (!u.username) return;
    ask({
      title: t("chat.removeTitle", { name: handle(u) ?? "" }),
      action: t("chat.remove"),
      run: async () => {
        await clientApi(`/conversations/${conv.id}/members/${encodeURIComponent(u.username!)}`, { method: "DELETE" });
        onChange({ ...conv, members: members.filter((x) => x.id !== u.id), members_count: Math.max(0, count - 1) });
      },
    });
  }

  function leave() {
    const meUser = members.find((x) => x.id === me.id) ?? me;
    ask({
      title: isGroup ? t("chat.leaveTitle") : t("chat.hideTitle"),
      lead: isGroup ? t("chat.leaveLead") : t("chat.hideLead"),
      action: isGroup ? t("chat.leave") : t("chat.hide"),
      run: async () => {
        await clientApi(`/conversations/${conv.id}/members/${encodeURIComponent(meUser.username ?? String(me.id))}`, { method: "DELETE" });
        onLeft();
        router.push("/mensajes");
      },
    });
  }

  function block() {
    if (!other?.username) return;
    ask({
      title: t("safety.blockTitle", { user: other.username }),
      lead: t("chat.blockLead"),
      action: t("safety.block"),
      run: async () => {
        await clientApi(`/users/${encodeURIComponent(other.username!)}/block`, { method: "POST" });
        setBlocked(true);
        toast(t("safety.blockedToast", { user: other.username! }));
      },
    });
  }

  async function unblock() {
    if (!other?.username) return;
    try {
      await clientApi(`/users/${encodeURIComponent(other.username)}/block`, { method: "DELETE" });
      setBlocked(false);
      toast(t("safety.unblockedToast", { user: other.username }));
    } catch (e) {
      toast(e instanceof Error ? e.message : t("common.tryAgain"));
    }
  }

  if (adding) {
    return (
      <Sheet title={t("chat.addPeople")} onClose={() => setAdding(null)}>
        <div className={s.sheetBody}>
          <PeoplePicker selected={adding} onChange={setAdding} exclude={[me.id, ...members.map((x) => x.id)]} max={Math.max(0, MAX_GROUP - count)} />
          <button type="button" className="btn" disabled={!adding.length || busy === "add"} onClick={addMembers}>
            {busy === "add" ? t("chat.adding") : t("chat.addCount", { count: adding.length })}
          </button>
        </div>
      </Sheet>
    );
  }

  return (
    <Sheet title={isGroup ? t("chat.groupInfo") : t("chat.info")} onClose={onClose}>
      <div className={s.sheetBody}>
        <div className={s.infoTop}>
          <ConvAvatar conv={conv} meId={me.id} size={72} />
          <div className={s.infoName}>
            <b>{titleOf(conv, me.id, t)}</b>
            {isGroup ? <span>{t("chat.membersCount", { count })}</span> : other?.username && <Link href={`/u/${other.username}`}>{t("chat.seeProfile")}</Link>}
          </div>
        </div>

        {isGroup && admin && (
          <>
            <form
              className={s.renameRow}
              onSubmit={(e) => {
                e.preventDefault();
                if (title.trim() && title.trim() !== conv.title) patch({ title: title.trim() }, "title", t("chat.renamed"));
              }}
            >
              <label className="field" style={{ flex: 1 }}>
                {t("chat.groupName")}
                <input className="input" value={title} maxLength={MAX_TITLE} onChange={(e) => setTitle(e.target.value)} />
              </label>
              <button className={s.smallBtn} disabled={!title.trim() || title.trim() === conv.title || busy === "title"}>
                {t("chat.save")}
              </button>
            </form>
            <button type="button" className={s.rowBtn} disabled={busy === "avatar"} onClick={() => photoRef.current?.click()}>
              {busy === "avatar" ? t("chat.uploadingPhoto") : t("chat.changePhoto")}
            </button>
            <input ref={photoRef} type="file" accept="image/*,.heic,.heif" hidden onChange={(e) => changePhoto(e.target.files?.[0])} />
          </>
        )}

        <label className={s.toggleRow}>
          <span>{t("chat.mute")}</span>
          <input type="checkbox" role="switch" checked={Boolean(conv.muted)} disabled={busy === "muted"} onChange={(e) => patch({ muted: e.target.checked }, "muted")} />
        </label>

        {isGroup && (
          <section className={s.members} aria-label={t("chat.members")}>
            <div className={s.membersHead}>
              <h3>{t("chat.members")}</h3>
              {admin && count < MAX_GROUP && (
                <button type="button" className="link-btn" onClick={() => setAdding([])}>
                  {t("chat.addPeople")}
                </button>
              )}
            </div>
            <ul>
              {members.map((u) => (
                <li key={u.id} className={s.memberRow}>
                  <Avatar user={{ ...u, avatar_url: u.avatar_url ?? undefined }} size={36} />
                  <span className={s.pickMain}>
                    {u.username ? <Link href={`/u/${u.username}`}>{nameOf(u, t)}</Link> : <b>{nameOf(u, t)}</b>}
                    <span>
                      {[u.id === me.id ? t("chat.you") : u.username ? `@${u.username}` : "", u.role === "admin" ? t("chat.admin") : ""].filter(Boolean).join(" · ")}
                    </span>
                  </span>
                  {admin && u.id !== me.id && u.username && (
                    <button type="button" className={`${s.smallBtn} ${s.ghost}`} onClick={() => removeMember(u)}>
                      {t("chat.remove")}
                    </button>
                  )}
                </li>
              ))}
              {count > members.length && <li className={s.note}>{t("chat.moreMembers", { count: count - members.length })}</li>}
            </ul>
          </section>
        )}

        <div className={s.dangerZone}>
          {isGroup ? (
            <button type="button" className={`${s.rowBtn} ${s.dangerText}`} onClick={leave}>
              {t("chat.leave")}
            </button>
          ) : (
            other?.username && (
              <>
                {blocked ? (
                  <button type="button" className={s.rowBtn} onClick={unblock}>
                    {t("safety.unblock")}
                  </button>
                ) : (
                  <button type="button" className={`${s.rowBtn} ${s.dangerText}`} onClick={block}>
                    {t("chat.blockUser", { user: other.username })}
                  </button>
                )}
                <button type="button" className={`${s.rowBtn} ${s.dangerText}`} onClick={() => report.current?.open()}>
                  {t("chat.reportUser", { user: other.username })}
                </button>
                {me.username && (
                  <button type="button" className={`${s.rowBtn} ${s.dangerText}`} onClick={leave}>
                    {t("chat.hide")}
                  </button>
                )}
              </>
            )
          )}
        </div>
      </div>
      {other && <ReportDialog ref={report} target={{ type: "user", id: other.username ?? other.id }} />}
      {confirmDialog}
    </Sheet>
  );
}
