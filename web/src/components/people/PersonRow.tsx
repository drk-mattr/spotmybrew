"use client";

import Link from "next/link";
import { usePathname } from "next/navigation";
import { useEffect, useRef, useState, type CSSProperties } from "react";
import { clientApi } from "@/lib/client";
import { PEOPLE, SAFETY } from "@/lib/copy";
import { loginHref } from "@/lib/links";
import type { User } from "@/lib/types";
import Avatar from "../Avatar";
import { Dots } from "../safety/CheckinMenu";
import { toast } from "../safety/Toaster";
import { useDismiss } from "../safety/useDismiss";
import Confirm, { type ConfirmHandle } from "./Confirm";
import menu from "../safety/Safety.module.css";
import styles from "./People.module.css";

export type Person = Pick<User, "id" | "username" | "display_name" | "avatar_url" | "following" | "follows_you" | "blocked" | "follow_id">;
export type Viewer = { id: number; username: string | null } | null;

const canHover = () => typeof window !== "undefined" && window.matchMedia("(hover: hover)").matches;

// Botón de seguir con actualización optimista. "Siguiendo" muestra "Dejar de seguir" al pasar el mouse;
// en pantallas táctiles pide confirmación antes de dejar de seguir.
export function FollowToggle({ person, onChange }: { person: Person; onChange?: (p: Person) => void }) {
  const [following, setFollowing] = useState(Boolean(person.following));
  const [busy, setBusy] = useState(false);
  const confirm = useRef<ConfirmHandle>(null);
  const username = person.username!;

  async function set(value: boolean) {
    setFollowing(value);
    onChange?.({ ...person, following: value });
    setBusy(true);
    try {
      await clientApi(`/users/${encodeURIComponent(username)}/follow`, { method: value ? "POST" : "DELETE" });
    } catch (e) {
      setFollowing(!value);
      onChange?.({ ...person, following: !value });
      toast(e instanceof Error ? e.message : SAFETY.failed);
    } finally {
      setBusy(false);
    }
  }

  function click() {
    if (!following) return set(true);
    if (canHover()) return set(false);
    confirm.current?.open();
  }

  return (
    <>
      <button
        type="button"
        className={following ? styles.follow : `${styles.follow} ${styles.on}`}
        disabled={busy}
        onClick={click}
        aria-pressed={following}
        data-unfollow={following ? PEOPLE.unfollow : undefined}
      >
        <span>{following ? PEOPLE.followingBtn : person.follows_you ? PEOPLE.followBack : PEOPLE.follow}</span>
      </button>
      <Confirm
        ref={confirm}
        title={PEOPLE.unfollowTitle(username)}
        action={PEOPLE.unfollow}
        onConfirm={async () => {
          await set(false);
        }}
      />
    </>
  );
}

// "⋯" de una persona en la lista: Quitar seguidor (solo en MIS seguidores) y Bloquear. Ambos piden confirmación.
function PersonMenu({ person, canRemove, onGone }: { person: Person; canRemove: boolean; onGone: (p: Person) => () => void }) {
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
      toast(e instanceof Error ? e.message : SAFETY.failed);
    }
  }

  return (
    <>
      <details className={menu.menu} ref={ref} onToggle={onToggle}>
        <summary aria-label={PEOPLE.menu(username)}>
          <Dots />
        </summary>
        <div className={menu.pop} style={pos} onClick={() => ref.current && (ref.current.open = false)}>
          {canRemove && (
            <button type="button" onClick={() => remove.current?.open()}>
              {PEOPLE.removeFollower}
            </button>
          )}
          <button type="button" className={menu.danger} onClick={() => block.current?.open()}>
            {SAFETY.block}
          </button>
        </div>
      </details>
      <Confirm
        ref={remove}
        title={PEOPLE.removeTitle(username)}
        lead={PEOPLE.removeLead}
        action={PEOPLE.removeFollower}
        onConfirm={() => run(`/users/${encodeURIComponent(username)}/follower`, "DELETE", PEOPLE.removedToast(username))}
      />
      <Confirm
        ref={block}
        title={SAFETY.blockTitle(username)}
        items={SAFETY.blockEffects}
        action={SAFETY.block}
        busyLabel={SAFETY.blocking}
        onConfirm={() => run(`/users/${encodeURIComponent(username)}/block`, "POST", SAFETY.blockedToast(username))}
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
  const pathname = usePathname();
  const isSelf = viewer != null && viewer.id === person.id;
  const name = person.display_name || person.username || "Alguien";
  const href = person.username ? `/u/${person.username}` : null;

  const main = (
    <>
      <Avatar user={person} size={44} />
      <span className={styles.text}>
        <span className={styles.name}>{name}</span>
        <span className={styles.nameLine}>
          {person.username && <span className={styles.handle}>@{person.username}</span>}
          {person.follows_you && !isSelf && <span className={styles.badge}>{PEOPLE.followsYou}</span>}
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
          <FollowToggle key={String(person.following)} person={person} onChange={onChange} />
        ) : (
          <Link href={loginHref(pathname)} className={`${styles.follow} ${styles.on}`}>
            <span>{PEOPLE.follow}</span>
          </Link>
        )
      )}
      {withMenu && viewer && !isSelf && person.username && onGone && <PersonMenu person={person} canRemove={canRemove} onGone={onGone} />}
    </li>
  );
}
