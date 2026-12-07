"use client";

import Link from "next/link";
import { usePathname } from "next/navigation";
import { useEffect, useRef, useState, type CSSProperties } from "react";
import { clientApi } from "@/lib/client";
import { useT } from "@/i18n/client";
import { loginHref } from "@/lib/links";
import { followStatusOf, type User } from "@/lib/types";
import Avatar from "../Avatar";
import { Dots } from "../safety/CheckinMenu";
import { toast } from "../safety/Toaster";
import { useDismiss } from "../safety/useDismiss";
import Confirm, { type ConfirmHandle } from "./Confirm";
import LockBadge from "./LockBadge";
import { useFollow } from "./useFollow";
import menu from "../safety/Safety.module.css";
import styles from "./People.module.css";

export type Person = Pick<User, "id" | "username" | "display_name" | "avatar_url" | "following" | "follows_you" | "blocked" | "follow_id" | "private" | "follow_status">;
export type Viewer = { id: number; username: string | null } | null;

const canHover = () => typeof window !== "undefined" && window.matchMedia("(hover: hover)").matches;

// Botón de seguir con actualización optimista. "Siguiendo" muestra "Dejar de seguir" al pasar el mouse;
// en pantallas táctiles pide confirmación antes de dejar de seguir. Cuenta privada (v10): "Solicitado" hasta que
// acepte; tocarlo cancela la solicitud (con confirmación en táctil).
export function FollowToggle({ person, onChange }: { person: Person; onChange?: (p: Person) => void }) {
  const t = useT();
  const username = person.username!;
  const { status, busy, set: setFollow } = useFollow(username, followStatusOf(person), Boolean(person.private));
  const confirm = useRef<ConfirmHandle>(null);

  async function set(value: boolean) {
    try {
      const next = await setFollow(value);
      onChange?.({ ...person, following: next === "following", follow_status: next });
    } catch (e) {
      toast(e instanceof Error ? e.message : t("common.tryAgain"));
    }
  }

  function click() {
    if (status === "none") return set(true);
    if (canHover()) return set(false);
    confirm.current?.open();
  }

  const on = status !== "none";
  return (
    <>
      <button
        type="button"
        className={on ? styles.follow : `${styles.follow} ${styles.on}`}
        disabled={busy}
        onClick={click}
        aria-pressed={on}
        data-unfollow={status === "following" ? t("people.unfollow") : status === "requested" ? t("people.cancelRequest") : undefined}
      >
        <span>{status === "following" ? t("people.followingBtn") : status === "requested" ? t("people.requested") : person.follows_you ? t("people.followBack") : t("people.follow")}</span>
      </button>
      <Confirm
        ref={confirm}
        title={status === "requested" ? t("people.cancelRequestTitle", { user: username }) : t("people.unfollowTitle", { user: username })}
        action={status === "requested" ? t("people.cancelRequest") : t("people.unfollow")}
        onConfirm={async () => {
          await set(false);
        }}
      />
    </>
  );
}

// "⋯" de una persona en la lista: Quitar seguidor (solo en MIS seguidores) y Bloquear. Ambos piden confirmación.
function PersonMenu({ person, canRemove, onGone }: { person: Person; canRemove: boolean; onGone: (p: Person) => () => void }) {
  const t = useT();
  const ref = useRef<HTMLDetailsElement>(null);
  const remove = useRef<ConfirmHandle>(null);
  const block = useRef<ConfirmHandle>(null);
  const [pos, setPos] = useState<CSSProperties | undefined>();
  const username = person.username!;
  useDismiss(ref);

  // La lista vive en un diálogo con scroll: el menú va fijo junto al botón y se cierra al desplazar.
  useEffect(() => {
    if (!pos) return;
    const close = () => {
      if (ref.current) ref.current.open = false;
      setPos(undefined);
    };
    window.addEventListener("scroll", close, { passive: true, capture: true });
    window.addEventListener("resize", close);
    return () => {
      window.removeEventListener("scroll", close, { capture: true });
      window.removeEventListener("resize", close);
    };
  }, [pos]);

  function onToggle() {
    const el = ref.current;
    if (!el?.open) return setPos(undefined);
    const r = el.querySelector("summary")!.getBoundingClientRect();
    const below = window.innerHeight - r.bottom > 130;
    setPos({ position: "fixed", right: Math.max(8, window.innerWidth - r.right), ...(below ? { top: r.bottom + 6 } : { bottom: window.innerHeight - r.top + 6, top: "auto" }) });
  }

  // Optimista: la fila desaparece al confirmar; si el API falla, regresa y el diálogo muestra el error.
  async function run(path: string, method: string, toastText: string) {
    const undo = onGone(person);
    try {
      await clientApi(path, { method });
      toast(toastText);
    } catch (e) {
      undo();
      toast(e instanceof Error ? e.message : t("common.tryAgain"));
    }
  }

  return (
    <>
      <details className={menu.menu} ref={ref} onToggle={onToggle}>
        <summary aria-label={t("people.menu", { user: username })}>
          <Dots />
        </summary>
        <div className={menu.pop} style={pos} onClick={() => ref.current && (ref.current.open = false)}>
          {canRemove && (
            <button type="button" onClick={() => remove.current?.open()}>
              {t("people.removeFollower")}
            </button>
          )}
          <button type="button" className={menu.danger} onClick={() => block.current?.open()}>
            {t("safety.block")}
          </button>
        </div>
      </details>
      <Confirm
        ref={remove}
        title={t("people.removeTitle", { user: username })}
        lead={t("people.removeLead")}
        action={t("people.removeFollower")}
        onConfirm={() => run(`/users/${encodeURIComponent(username)}/follower`, "DELETE", t("people.removedToast", { user: username }))}
      />
      <Confirm
        ref={block}
        title={t("safety.blockTitle", { user: username })}
        lead={t("safety.blockLead", { user: username })}
        items={t.raw<string[]>("safety.blockEffects")}
        action={t("safety.block")}
        busyLabel={t("safety.blocking")}
        onConfirm={() => run(`/users/${encodeURIComponent(username)}/block`, "POST", t("safety.blockedToast", { user: username }))}
      />
    </>
  );
}

// Fila de persona: avatar, nombre, @usuario, "Te sigue", botón de seguir y (opcional) el "⋯".
// `onGone(p)`: la fila se quita de la lista (quitar seguidor o bloquear); regresa cómo devolverla si el API falla.
export default function PersonRow({
  person,
  viewer,
  withMenu = false,
  canRemove = false,
  onChange,
  onGone,
  onNavigate,
}: {
  person: Person;
  viewer: Viewer;
  withMenu?: boolean;
  canRemove?: boolean;
  onChange?: (p: Person) => void;
  onGone?: (p: Person) => () => void;
  onNavigate?: () => void;
}) {
  const t = useT();
  const pathname = usePathname();
  const isSelf = viewer != null && viewer.id === person.id;
  const name = person.display_name || person.username || t("common.someone");
  const href = person.username ? `/u/${person.username}` : null;

  const main = (
    <>
      <Avatar user={person} size={44} />
      <span className={styles.text}>
        <span className={styles.name}>
          {name}
          {person.private && <LockBadge />}
        </span>
        <span className={styles.nameLine}>
          {person.username && <span className={styles.handle}>@{person.username}</span>}
          {person.follows_you && !isSelf && <span className={styles.badge}>{t("people.followsYou")}</span>}
        </span>
      </span>
    </>
  );

  return (
    <li className={styles.row}>
      {href ? (
        <Link href={href} className={styles.main} onClick={onNavigate}>
          {main}
        </Link>
      ) : (
        <div className={styles.main}>{main}</div>
      )}
      {!isSelf && person.username && !person.blocked && (
        viewer ? (
          <FollowToggle key={followStatusOf(person)} person={person} onChange={onChange} />
        ) : (
          <Link href={loginHref(pathname)} className={`${styles.follow} ${styles.on}`}>
            <span>{t("people.follow")}</span>
          </Link>
        )
      )}
      {withMenu && viewer && !isSelf && person.username && onGone && <PersonMenu person={person} canRemove={canRemove} onGone={onGone} />}
    </li>
  );
}
