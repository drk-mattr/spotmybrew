"use client";

import Link from "next/link";
import { useRouter } from "next/navigation";
import { useEffect, useRef } from "react";
import Avatar from "./Avatar";
import { ADMIN } from "@/lib/copy";

type Viewer = { id: number; username: string | null; display_name: string | null; avatar_url?: string; admin?: boolean };

// Avatar con menú: perfil, feed y cerrar sesión. <details> para que funcione aun sin JS.
export default function UserMenu({ viewer }: { viewer: Viewer }) {
  const router = useRouter();
  const ref = useRef<HTMLDetailsElement>(null);

  useEffect(() => {
    const close = (e: MouseEvent) => {
      if (ref.current?.open && !ref.current.contains(e.target as Node)) ref.current.open = false;
    };
    document.addEventListener("click", close);
    return () => document.removeEventListener("click", close);
  }, []);

  async function logout() {
    await fetch("/api/session", { method: "DELETE" });
    router.replace("/");
    router.refresh();
  }

  return (
    <details className="user-menu" ref={ref}>
      <summary aria-label="Tu cuenta">
        <Avatar user={viewer} size={38} accent />
      </summary>
      <div className="user-menu-pop" onClick={() => ref.current && (ref.current.open = false)}>
        <div className="user-menu-who">
          <b>{viewer.display_name || viewer.username}</b>
          {viewer.username && <span>@{viewer.username}</span>}
        </div>
        <Link href="/perfil">Mi perfil</Link>
        <Link href="/inicio">Mi feed</Link>
        <Link href="/calificar">Calificar un lugar</Link>
        <Link href="/soporte">Ayuda y soporte</Link>
        {viewer.admin && <Link href="/admin">{ADMIN.menu}</Link>}
        <button type="button" onClick={logout}>
          Cerrar sesión
        </button>
      </div>
    </details>
  );
}
