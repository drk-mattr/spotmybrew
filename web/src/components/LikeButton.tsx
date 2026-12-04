"use client";

import { usePathname, useRouter } from "next/navigation";
import { useRef, useState } from "react";
import { createPortal } from "react-dom";
import { clientApi } from "@/lib/client";
import { useT } from "@/i18n/client";
import { loginHref } from "@/lib/links";
import { getToggle, setToggle, useToggle } from "@/lib/toggles";
import { Close, Heart } from "./Icons";
import PeopleList from "./people/PeopleList";
import type { Viewer } from "./people/PersonRow";
import { toast } from "./safety/Toaster";
import styles from "./people/People.module.css";

// Corazón de un check-in: like optimista (se corrige con lo que diga el API) y el número abre "Les gustó".
// Sin sesión el corazón lleva a entrar y regresa a esta página. `tone="photo"`: sobre fondo oscuro (visor).
export default function LikeButton({
  checkinId,
  count = 0,
  liked = false,
  viewer,
  tone,
}: {
  checkinId: number;
  count?: number;
  liked?: boolean;
  viewer: Viewer;
  tone?: "photo";
}) {
  const t = useT();
  const router = useRouter();
  const pathname = usePathname();
  const key = `like:${checkinId}`;
  const state = useToggle(key, { on: liked, count });
  const n = state.count ?? count;
  const busy = useRef(false);
  const dialog = useRef<HTMLDialogElement>(null);
  const [open, setOpen] = useState(false);

  async function toggle() {
    if (!viewer) return router.push(loginHref(pathname));
    if (busy.current) return;
    busy.current = true;
    const before = getToggle(key) ?? { on: liked, count };
    const on = !before.on;
    setToggle(key, { on, count: Math.max(0, (before.count ?? 0) + (on ? 1 : -1)) });
    try {
      const res = await clientApi<{ liked: boolean; likes_count: number }>(`/checkins/${checkinId}/like`, { method: on ? "POST" : "DELETE" });
      setToggle(key, { on: res.liked, count: res.likes_count });
    } catch (e) {
      setToggle(key, before);
      toast(e instanceof Error && e.message ? e.message : t("likes.failed"));
    } finally {
      busy.current = false;
    }
  }

  function showLikers() {
    if (n === 0) return;
    setOpen(true);
    requestAnimationFrame(() => dialog.current?.showModal());
  }

  return (
    <span className="like" data-on={state.on || undefined} data-tone={tone}>
      <button type="button" className="like-heart" onClick={toggle} aria-pressed={state.on} aria-label={state.on ? t("likes.unlike") : t("likes.like")} title={state.on ? t("likes.unlike") : t("likes.like")}>
        <Heart size={20} filled={state.on} width={2.1} />
      </button>
      <button type="button" className="like-count" onClick={showLikers} disabled={n === 0} aria-label={t("likes.count", { count: n })} title={n > 0 ? t("likes.title") : undefined}>
        {n}
      </button>
      {open && createPortal(
        <dialog
          ref={dialog}
          className={styles.dialog}
          aria-label={t("likes.title")}
          onClose={() => setOpen(false)}
          onClick={(e) => {
            e.stopPropagation();
            if (e.target === dialog.current) dialog.current?.close();
          }}
        >
          <div className={styles.head}>
            <h2>{t("likes.title")}</h2>
            <button type="button" className={styles.close} onClick={() => dialog.current?.close()} aria-label={t("common.close")}>
              <Close size={18} />
            </button>
          </div>
          <div className={styles.body}>
            <PeopleList source={{ list: "likes", checkinId }} viewer={viewer} onNavigate={() => dialog.current?.close()} />
          </div>
        </dialog>,
        document.body,
      )}
    </span>
  );
}
