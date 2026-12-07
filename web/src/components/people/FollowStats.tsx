"use client";

import Link from "next/link";
import { useRouter } from "next/navigation";
import { useRef, useState } from "react";
import { createPortal } from "react-dom";
import { useT } from "@/i18n/client";
import { loginHref } from "@/lib/links";
import { Close } from "../Icons";
import PeopleList from "./PeopleList";
import type { Viewer } from "./PersonRow";
import styles from "./People.module.css";

type List = "seguidores" | "siguiendo";

// "Siguiendo" y "Seguidores" del perfil. En escritorio abren un diálogo con pestañas; en móvil (o sin JS)
// son links a /u/[username]/seguidores y /siguiendo. Sin sesión llevan a entrar (las listas piden cuenta).
export default function FollowStats({
  username,
  followers,
  following,
  viewer,
  className,
  locked = false,
}: {
  username: string;
  followers: number;
  following: number;
  viewer: Viewer;
  // Clase de cada número (el perfil usa la suya); por defecto la de People.module.css.
  className?: string;
  // Cuenta privada que no sigues (v10): solo los números, sin abrir las listas.
  locked?: boolean;
}) {
  const router = useRouter();
  const t = useT();
  const ref = useRef<HTMLDialogElement>(null);
  const [list, setList] = useState<List | null>(null);
  const changed = useRef(false);
  const mine = viewer?.username === username;
  const href = (l: List) => (viewer ? `/u/${username}/${l}` : loginHref(`/u/${username}/${l}`));

  function open(e: React.MouseEvent, l: List) {
    if (!viewer || !window.matchMedia("(min-width: 640px)").matches) return;
    e.preventDefault();
    setList(l);
    requestAnimationFrame(() => !ref.current?.open && ref.current?.showModal());
  }

  function onClose() {
    setList(null);
    // Seguir / quitar desde la lista cambia los conteos del perfil de atrás.
    if (changed.current) router.refresh();
    changed.current = false;
  }

  const count = { seguidores: followers, siguiendo: following };
  const label = { seguidores: t("people.followers"), siguiendo: t("people.following") };

  if (locked)
    return (
      <>
        {(["seguidores", "siguiendo"] as List[]).map((l) => (
          <div key={l} className={(className ?? styles.stat).replace(/\blink\b/, "").trim()}>
            <b>{t.n(count[l])}</b>
            <span>{label[l]}</span>
          </div>
        ))}
      </>
    );

  return (
    <>
      {(["seguidores", "siguiendo"] as List[]).map((l) => (
        <Link key={l} href={href(l)} className={className ?? styles.stat} onClick={(e) => open(e, l)}>
          <b>{t.n(count[l])}</b>
          <span>{label[l]}</span>
        </Link>
      ))}
      {/* El diálogo va en <body>: dentro del perfil heredaría los estilos de las tarjetas. */}
      {list && createPortal(
      <dialog ref={ref} className={styles.dialog} aria-label={list ? label[list] : t("people.followers")} onClose={onClose} onClick={(e) => e.target === ref.current && ref.current?.close()}>
        {list && (
          <>
            <div className={styles.head}>
              <h2>@{username}</h2>
              <button type="button" className={styles.close} onClick={() => ref.current?.close()} aria-label={t("common.close")}>
                <Close size={18} />
              </button>
            </div>
            <div className={styles.tabs} role="tablist">
              {(["seguidores", "siguiendo"] as List[]).map((l) => (
                <button key={l} type="button" role="tab" aria-selected={list === l} onClick={() => setList(l)}>
                  <b>{t.n(count[l])}</b>
                  {label[l]}
                </button>
              ))}
            </div>
            <div className={styles.body}>
              <PeopleList
                key={list}
                source={{ list, username }}
                viewer={viewer}
                mine={mine}
                onChanged={() => (changed.current = true)}
                onNavigate={() => ref.current?.close()}
              />
            </div>
          </>
        )}
      </dialog>, document.body)}
    </>
  );
}
