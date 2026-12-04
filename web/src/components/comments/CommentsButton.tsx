"use client";

import { useState } from "react";
import { useT } from "@/i18n/client";
import { useToggle } from "@/lib/toggles";
import { Comment as CommentIcon } from "../Icons";
import CommentsSheet, { commentsKey, type CommentsTarget } from "./CommentsSheet";
import styles from "../Actions.module.css";

// Botón "comentar" de la tarjeta: ícono + número; abre la hoja de comentarios.
// Solo se pinta si el autor los tiene habilitados o ya hay comentarios (lo decide quien lo usa).
// `defaultOpen`: abre la hoja al cargar (viene de una notificación). `bare`: sin botón, solo la hoja.
export default function CommentsButton({
  target,
  count = 0,
  viewerId,
  defaultOpen = false,
  bare = false,
}: {
  target: CommentsTarget;
  count?: number;
  viewerId: number | null;
  defaultOpen?: boolean;
  bare?: boolean;
}) {
  const t = useT();
  const [open, setOpen] = useState(defaultOpen);
  const n = useToggle(commentsKey(target.checkinId), { on: false, count }).count ?? count;

  if (bare) return open ? <CommentsSheet target={target} viewerId={viewerId} onClose={() => setOpen(false)} /> : null;

  return (
    <>
      <button type="button" className={styles.action} onClick={() => setOpen(true)} aria-haspopup="dialog" aria-label={t("comments.count", { count: n })} title={t("comments.title")}>
        <CommentIcon size={19} width={2.1} />
        {n > 0 && <span>{t.n(n)}</span>}
      </button>
      {open && <CommentsSheet target={target} viewerId={viewerId} onClose={() => setOpen(false)} />}
    </>
  );
}
