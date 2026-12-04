"use client";

import Link from "next/link";
import { useEffect, useState } from "react";
import { clientApi } from "@/lib/client";
import { useT } from "@/i18n/client";
import type { AdminUser } from "@/lib/types";
import Avatar from "../Avatar";
import { toast } from "../safety/Toaster";
import { dateTime, ListState } from "./Common";
import { useAsk } from "./useAsk";
import { usePaged } from "./usePaged";
import styles from "./Admin.module.css";

// Usuarios: buscar por @usuario, nombre o correo; banear / desbanear y borrar (con confirmación).
// No se puede banear ni borrar a un admin (ni a ti), así que esos botones no salen.
export default function Users({ meId }: { meId: number }) {
  const t = useT();
  const [q, setQ] = useState("");
  const [query, setQuery] = useState("");
  useEffect(() => {
    const timer = setTimeout(() => setQuery(q.trim()), 300);
    return () => clearTimeout(timer);
  }, [q]);
  const list = usePaged<AdminUser>(`/admin/users${query ? `?${new URLSearchParams({ q: query })}` : ""}`);
  const [ask, dialog] = useAsk();

  function ban(u: AdminUser) {
    const name = u.username ?? String(u.id);
    ask({
      title: t("admin.banTitle", { user: name }),
      lead: t("admin.banLead"),
      action: t("admin.ban"),
      run: async () => {
        await clientApi(`/admin/users/${encodeURIComponent(name)}/ban`, { method: "POST" });
        list.update(u.id, { banned_at: new Date().toISOString() });
        toast(t("admin.banned", { user: name }));
      },
    });
  }

  function unban(u: AdminUser) {
    const name = u.username ?? String(u.id);
    ask({
      title: t("adminUi.unbanTitle", { user: name }),
      lead: t("adminUi.unbanLead"),
      action: t("admin.unban"),
      danger: false,
      run: async () => {
        await clientApi(`/admin/users/${encodeURIComponent(name)}/ban`, { method: "DELETE" });
        list.update(u.id, { banned_at: null });
        toast(t("admin.unbanned", { user: name }));
      },
    });
  }

  function destroy(u: AdminUser) {
    const name = u.username ?? String(u.id);
    ask({
      title: t("admin.deleteUserTitle", { user: name }),
      lead: t("admin.deleteUserLead"),
      action: t("admin.deleteUser"),
      run: async () => {
        await clientApi(`/admin/users/${encodeURIComponent(name)}`, { method: "DELETE" });
        list.remove(u.id);
        toast(t("admin.userDeleted", { user: name }));
      },
    });
  }

  return (
    <>
      <div className={styles.bar}>
        <input className={styles.search} type="search" placeholder={t("admin.searchUsers")} aria-label={t("admin.searchUsers")} value={q} onChange={(e) => setQ(e.target.value)} />
      </div>
      <div className={styles.list}>
        {list.items.map((u) => {
          const protectedUser = u.admin || u.id === meId || !u.username;
          return (
            <article key={u.id} className={styles.item}>
              <Avatar user={u} size={44} />
              <div className={styles.main}>
                <span className={styles.line}>
                  {u.username ? <Link href={`/u/${u.username}`}>@{u.username}</Link> : <b>{t("adminUi.noUsername")}</b>}
                  {u.display_name && <span className="muted">{u.display_name}</span>}
                  {u.admin && <span className={`${styles.tag} ${styles.green}`}>{t("admin.adminTag")}</span>}
                  {u.banned_at && <span className={`${styles.tag} ${styles.red}`}>{t("admin.bannedTag")}</span>}
                </span>
                <span className={styles.sub}>
                  {u.email && <span>{u.email}</span>}
                  <span>{t("adminUi.checkins", { count: u.checkins_count })}</span>
                  <span>{t("adminUi.followers", { count: u.followers_count })}</span>
                  {u.created_at && (
                    <span>
                      {t("admin.joined")} {dateTime(u.created_at, t)}
                    </span>
                  )}
                </span>
              </div>
              {!protectedUser && (
                <div className={styles.actions}>
                  {u.banned_at ? (
                    <button type="button" className={styles.btn} onClick={() => unban(u)}>
                      {t("admin.unban")}
                    </button>
                  ) : (
                    <button type="button" className={`${styles.btn} ${styles.danger}`} onClick={() => ban(u)}>
                      {t("admin.ban")}
                    </button>
                  )}
                  <button type="button" className={`${styles.btn} ${styles.danger}`} onClick={() => destroy(u)}>
                    {t("admin.deleteUser")}
                  </button>
                </div>
              )}
            </article>
          );
        })}
      </div>
      <ListState loading={list.loading} error={list.error} empty={list.items.length === 0} emptyText={list.loading ? t("common.loading") : t("admin.emptyUsers")} next={list.next} onMore={list.more} onRetry={list.reload} />
      {dialog}
    </>
  );
}
