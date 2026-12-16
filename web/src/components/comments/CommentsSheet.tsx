"use client";

import Link from "next/link";
import { usePathname } from "next/navigation";
import { useCallback, useEffect, useRef, useState } from "react";
import { createPortal } from "react-dom";
import { useT } from "@/i18n/client";
import { clientApi } from "@/lib/client";
import { timeAgo } from "@/lib/format";
import { loginHref } from "@/lib/links";
import { getToggle, setToggle } from "@/lib/toggles";
import type { Comment, CommentsPage } from "@/lib/types";
import { useAsk } from "../admin/useAsk";
import Avatar from "../Avatar";
import MentionField from "../MentionField";
import MentionText from "../MentionText";
import { Close } from "../Icons";
import ReportDialog, { type ReportDialogHandle } from "../safety/ReportDialog";
import { Dots } from "../safety/CheckinMenu";
import { toast } from "../safety/Toaster";
import { useDismiss } from "../safety/useDismiss";
import safety from "../safety/Safety.module.css";
import styles from "./Comments.module.css";

export const MAX_COMMENT = 500;
export const commentsKey = (checkinId: number) => `comments:${checkinId}`;

export type CommentsTarget = {
  checkinId: number;
  // Setting del autor: si se pueden crear comentarios nuevos (los existentes siempre se leen).
  enabled?: boolean;
  // Subtítulo: "@ana en Café X".
  context?: string;
};

// Hoja de comentarios: lista (más viejos primero, "Ver anteriores" arriba), caja de texto si están habilitados,
// borrar (can_delete) y reportar. `viewerId` null = sin sesión.
export default function CommentsSheet({ target, viewerId, onClose }: { target: CommentsTarget; viewerId: number | null; onClose: () => void }) {
  const t = useT();
  const pathname = usePathname();
  const dialog = useRef<HTMLDialogElement>(null);
  const listEnd = useRef<HTMLDivElement>(null);
  const input = useRef<HTMLTextAreaElement>(null);
  const report = useRef<ReportDialogHandle>(null);
  const [ask, confirmDialog] = useAsk();
  const [items, setItems] = useState<Comment[]>([]);
  const [before, setBefore] = useState<number | string | null>(null);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);
  const [text, setText] = useState("");
  const [sending, setSending] = useState(false);
  const [sendError, setSendError] = useState<string | null>(null);
  const [freshId, setFreshId] = useState<number | null>(null);
  const [reportId, setReportId] = useState<number | null>(null);
  const [enabled, setEnabled] = useState(target.enabled !== false);
  const { checkinId } = target;

  const syncCount = useCallback(
    (delta: number, exact?: number) => {
      const key = commentsKey(checkinId);
      const prev = getToggle(key)?.count ?? 0;
      setToggle(key, { on: false, count: exact ?? Math.max(0, prev + delta) });
    },
    [checkinId],
  );

  const load = useCallback(async () => {
    setLoading(true);
    setError(null);
    try {
      const page = await clientApi<CommentsPage>(`/checkins/${checkinId}/comments`);
      setItems(page.items ?? []);
      setBefore(page.next_before ?? null);
      requestAnimationFrame(() => listEnd.current?.scrollIntoView({ block: "end" }));
    } catch (e) {
      setError(e instanceof Error && e.message ? e.message : t("common.failed"));
    } finally {
      setLoading(false);
    }
  }, [checkinId, t]);

  useEffect(() => {
    dialog.current?.showModal();
    // Primera carga al abrir.
    // eslint-disable-next-line react-hooks/set-state-in-effect
    load();
  }, [load]);

  async function older() {
    if (before == null) return;
    setLoading(true);
    try {
      const page = await clientApi<CommentsPage>(`/checkins/${checkinId}/comments?before=${encodeURIComponent(String(before))}`);
      setItems((s) => [...(page.items ?? []).filter((c) => !s.some((x) => x.id === c.id)), ...s]);
      setBefore(page.next_before ?? null);
    } catch (e) {
      toast(e instanceof Error && e.message ? e.message : t("common.failed"));
    } finally {
      setLoading(false);
    }
  }

  async function send(e: React.FormEvent) {
    e.preventDefault();
    const body = text.trim();
    if (!body || body.length > MAX_COMMENT || sending) return;
    setSending(true);
    setSendError(null);
    try {
      const c = await clientApi<Comment>(`/checkins/${checkinId}/comments`, { method: "POST", body: JSON.stringify({ body }) });
      setItems((s) => [...s, { ...c, can_delete: c.can_delete ?? true }]);
      setFreshId(c.id);
      setText("");
      syncCount(1);
      requestAnimationFrame(() => listEnd.current?.scrollIntoView({ block: "end", behavior: "smooth" }));
    } catch (err) {
      const message = err instanceof Error && err.message ? err.message : t("comments.failed");
      setSendError(message);
      // 422: el autor los desactivó mientras tanto.
      if (/desactiv|disabled/i.test(message)) setEnabled(false);
    } finally {
      setSending(false);
    }
  }

  function remove(c: Comment) {
    ask({
      title: t("comments.deleteTitle"),
      lead: t("comments.deleteLead"),
      action: t("common.delete"),
      run: async () => {
        await clientApi(`/comments/${c.id}`, { method: "DELETE" });
        setItems((s) => s.filter((x) => x.id !== c.id));
        syncCount(-1);
        toast(t("comments.deleted"));
      },
    });
  }

  function openReport(id: number) {
    setReportId(id);
    requestAnimationFrame(() => report.current?.open());
  }

  const over = text.length > MAX_COMMENT;

  return createPortal(
    <dialog
      ref={dialog}
      className={styles.dialog}
      aria-labelledby={`comments-title-${checkinId}`}
      onClose={(e) => e.target === dialog.current && onClose()}
      onClick={(e) => {
        e.stopPropagation();
        if (e.target === dialog.current) dialog.current?.close();
      }}
    >
      <div className={styles.head}>
        <div className={styles.headText}>
          <h2 id={`comments-title-${checkinId}`}>{t("comments.title")}</h2>
          {target.context && <span>{target.context}</span>}
        </div>
        <button type="button" className={styles.close} onClick={() => dialog.current?.close()} aria-label={t("common.close")}>
          <Close size={18} />
        </button>
      </div>

      <div className={styles.body} aria-busy={loading}>
        {before != null && (
          <button type="button" className={styles.older} onClick={older} disabled={loading}>
            {loading ? t("common.loading") : t("comments.older")}
          </button>
        )}
        {error ? (
          <div className={styles.note} role="alert">
            <span>{error}</span>
            <button type="button" className="pill" onClick={load}>
              {t("common.retry")}
            </button>
          </div>
        ) : items.length === 0 ? (
          <div className={styles.note}>
            {loading ? (
              t("common.loading")
            ) : (
              <>
                <b>{t("comments.emptyTitle")}</b>
                <span>{enabled ? t("comments.empty") : t("comments.disabled")}</span>
              </>
            )}
          </div>
        ) : (
          <ul className={styles.list}>
            {items.map((c) => (
              <CommentItem
                key={c.id}
                comment={c}
                fresh={c.id === freshId}
                mine={viewerId != null && c.user.id === viewerId}
                loggedIn={viewerId != null}
                onDelete={() => remove(c)}
                onReport={() => openReport(c.id)}
                onNavigate={() => dialog.current?.close()}
              />
            ))}
          </ul>
        )}
        <div ref={listEnd} />
      </div>

      <div className={styles.foot}>
        {!enabled ? (
          <p className={styles.off}>{t("comments.disabled")}</p>
        ) : viewerId == null ? (
          <div className={styles.login}>
            <Link href={loginHref(pathname)} className="pill on">
              {t("comments.loginToComment")}
            </Link>
          </div>
        ) : (
          <form onSubmit={send}>
            <div className={styles.composer}>
              <label className="sr-only" htmlFor={`comment-input-${checkinId}`}>
                {t("comments.placeholder")}
              </label>
              <MentionField
                id={`comment-input-${checkinId}`}
                inputRef={input}
                className={styles.input}
                rows={1}
                value={text}
                placeholder={t("comments.placeholder")}
                onValueChange={setText}
                onKeyDown={(e) => {
                  if (e.key === "Enter" && !e.shiftKey && !e.nativeEvent.isComposing) {
                    e.preventDefault();
                    e.currentTarget.form?.requestSubmit();
                  }
                }}
              />
              <button className={styles.send} disabled={!text.trim() || over || sending}>
                {sending ? t("comments.sending") : t("comments.send")}
              </button>
            </div>
            {(sendError || text.length > MAX_COMMENT - 80) && (
              <div className={styles.meta}>
                <span className="error">{sendError}</span>
                {text.length > MAX_COMMENT - 80 && <span className={over ? styles.over : undefined}>{t("comments.left", { count: MAX_COMMENT - text.length })}</span>}
              </div>
            )}
          </form>
        )}
      </div>
      {reportId != null && <ReportDialog ref={report} target={{ type: "comment", id: reportId }} />}
      {confirmDialog}
    </dialog>,
    document.body,
  );
}

function CommentItem({
  comment,
  fresh,
  mine,
  loggedIn,
  onDelete,
  onReport,
  onNavigate,
}: {
  comment: Comment;
  fresh: boolean;
  mine: boolean;
  loggedIn: boolean;
  onDelete: () => void;
  onReport: () => void;
  onNavigate: () => void;
}) {
  const t = useT();
  const menu = useRef<HTMLDetailsElement>(null);
  useDismiss(menu);
  const { user } = comment;
  const name = user.username ? `@${user.username}` : user.display_name || t("common.someone");
  const canReport = loggedIn && !mine;
  return (
    <li className={`${styles.item} ${fresh ? styles.fresh : ""}`}>
      <Avatar user={user} size={34} />
      <div className={styles.itemMain}>
        <div className={styles.itemHead}>
          {user.username ? (
            <Link href={`/u/${user.username}`} onClick={onNavigate}>
              {name}
            </Link>
          ) : (
            <b>{name}</b>
          )}
          <time dateTime={comment.created_at} title={t.date(comment.created_at, { dateStyle: "medium" })}>
            {timeAgo(comment.created_at, t)}
          </time>
        </div>
        <p className={styles.text}>
          <MentionText text={comment.body} mentions={comment.mentions} onNavigate={onNavigate} />
        </p>
      </div>
      {(comment.can_delete || canReport) && (
        <details className={safety.menu} ref={menu}>
          <summary aria-label={t("comments.menu")}>
            <Dots />
          </summary>
          <div className={safety.pop} onClick={() => menu.current && (menu.current.open = false)}>
            {canReport && (
              <button type="button" onClick={onReport}>
                {t("safety.reportComment")}
              </button>
            )}
            {comment.can_delete && (
              <button type="button" className={safety.danger} onClick={onDelete}>
                {t("comments.delete")}
              </button>
            )}
          </div>
        </details>
      )}
    </li>
  );
}
