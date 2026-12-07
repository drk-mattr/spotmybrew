"use client";

import Link from "next/link";
import { useRouter } from "next/navigation";
import { useEffect, useRef } from "react";
import Avatar from "./Avatar";
import ScrollTopLink from "./ScrollTopLink";
import { useT } from "@/i18n/client";
import { shareInvite } from "./profile/InviteButton";

type Viewer = { id: number; username: string | null; display_name: string | null; avatar_url?: string; admin?: boolean; superadmin?: boolean; inviteUrl?: string | null; invitedCount?: number };

// Avatar con menú: perfil, feed, configuración y cerrar sesión. <details> para que funcione aun sin JS.
export default function UserMenu({ viewer }: { viewer: Viewer }) {
  const t = useT();
  const router = useRouter();
  const ref = useRef<HTMLDetailsElement>(null);

  useEffect(() => {
    const close = (e: MouseEvent) => {
      if (ref.current?.open && !ref.current.contains(e.target as Node)) ref.current.open = false;
    };
    document.addEventListener("click", close);
    return () => document.removeEventListener("click", close);
  }, []);

  // "Invitar amigos" (contrato v8): hoja de compartir del sistema si existe; si no, copia el link.
  function invite() {
    if (viewer.inviteUrl) shareInvite(viewer.inviteUrl, t);
  }

  async function logout() {
    await fetch("/api/session", { method: "DELETE" });
    router.replace("/");
    router.refresh();
  }

  return (
    <details className="user-menu" ref={ref}>
      <summary aria-label={t("account.menu")}>
        <Avatar user={viewer} size={38} accent />
      </summary>
      <div className="user-menu-pop" onClick={() => ref.current && (ref.current.open = false)}>
        <div className="user-menu-who">
          <b>{viewer.display_name || viewer.username}</b>
          {viewer.username && <span>@{viewer.username}</span>}
        </div>
        <ScrollTopLink scope="profile" username={viewer.username} href="/perfil">
          {t("account.myProfile")}
        </ScrollTopLink>
        <ScrollTopLink scope="feed" href="/inicio">
          {t("home.myFeed")}
        </ScrollTopLink>
        <Link href="/calificar">{t("home.introCta")}</Link>
        {viewer.inviteUrl && (
          <button type="button" className="user-menu-invite" onClick={invite}>
            <span>{t("invite.menu")}</span>
            {(viewer.invitedCount ?? 0) > 0 && <small>{t("invite.joined", { count: viewer.invitedCount ?? 0 })}</small>}
          </button>
        )}
        <Link href="/configuracion">{t("settings.title")}</Link>
        <Link href="/soporte">{t("account.help")}</Link>
        {viewer.admin && <Link href="/admin">{t("admin.menu")}</Link>}
        {viewer.superadmin && <Link href="/superadmin">{t("account.superadmin")}</Link>}
        <button type="button" onClick={logout}>
          {t("settings.logout")}
        </button>
      </div>
    </details>
  );
}
