"use client";

import Link from "next/link";
import { useEffect, useState } from "react";
import { clientApi } from "@/lib/client";
import { ADMIN } from "@/lib/copy";
import type { AdminUser } from "@/lib/types";
import Avatar from "../Avatar";
import { toast } from "../safety/Toaster";
import { fmtDate, ListState } from "./Common";
import { useAsk } from "./useAsk";
import { usePaged } from "./usePaged";
import styles from "./Admin.module.css";

// Usuarios: buscar por @usuario, nombre o correo; banear / desbanear y borrar (con confirmación).
// No se puede banear ni borrar a un admin (ni a ti), así que esos botones no salen.
export default function Users({ meId }: { meId: number }) {
  const [q, setQ] = useState("");
  const [query, setQuery] = useState("");
  useEffect(() => {
    const t = setTimeout(() => setQuery(q.trim()), 300);
    return () => clearTimeout(t);
  }, [q]);
  const list = usePaged<AdminUser>(`/admin/users${query ? `?${new URLSearchParams({ q: query })}` : ""}`);
  const [ask, dialog] = useAsk();

  function ban(u: AdminUser) {
    const name = u.username ?? String(u.id);
    ask({
      title: ADMIN.banTitle(name),
      lead: ADMIN.banLead,
      action: ADMIN.ban,
      run: async () => {
        await clientApi(`/admin/users/${encodeURIComponent(name)}/ban`, { method: "POST" });
        list.update(u.id, { banned_at: new Date().toISOString() });
        toast(ADMIN.banned(name));
      },
    });
  }

  function unban(u: AdminUser) {
    const name = u.username ?? String(u.id);
    ask({
      title: `¿${ADMIN.unban} a @${name}?`,
      lead: "Podrá volver a iniciar sesión y su contenido se vuelve a ver.",
      action: ADMIN.unban,
      danger: false,
      run: async () => {
        await clientApi(`/admin/users/${encodeURIComponent(name)}/ban`, { method: "DELETE" });
        list.update(u.id, { banned_at: null });
        toast(ADMIN.unbanned(name));
      },
    });
  }

  function destroy(u: AdminUser) {
    const name = u.username ?? String(u.id);
    ask({
      title: ADMIN.deleteUserTitle(name),
      lead: ADMIN.deleteUserLead,
      action: ADMIN.deleteUser,
      run: async () => {
        await clientApi(`/admin/users/${encodeURIComponent(name)}`, { method: "DELETE" });
        list.remove(u.id);
        toast(ADMIN.userDeleted(name));
      },
    });
  }

  return (
    <>
      <div className={styles.bar}>
        <input className={styles.search} type="search" placeholder={ADMIN.searchUsers} aria-label={ADMIN.searchUsers} value={q} onChange={(e) => setQ(e.target.value)} />
      </div>
      <div className={styles.list}>
        {list.items.map((u) => {
          const protectedUser = u.admin || u.id === meId || !u.username;
          return (
            <article key={u.id} className={styles.item}>
              <Avatar user={u} size={44} />
              <div className={styles.main}>
                <span className={styles.line}>
                  {u.username ? <Link href={`/u/${u.username}`}>@{u.username}</Link> : <b>sin usuario</b>}
                  {u.display_name && <span className="muted">{u.display_name}</span>}
                  {u.admin && <span className={`${styles.tag} ${styles.green}`}>{ADMIN.adminTag}</span>}
                  {u.banned_at && <span className={`${styles.tag} ${styles.red}`}>{ADMIN.bannedTag}</span>}
                </span>
                <span className={styles.sub}>
                  {u.email && <span>{u.email}</span>}
                  <span>{u.checkins_count} check-ins</span>
                  <span>{u.followers_count} seguidores</span>
                  {u.created_at && (
                    <span>
                      {ADMIN.joined} {fmtDate(u.created_at)}
                    </span>
                  )}
                </span>
              </div>
              {!protectedUser && (
                <div className={styles.actions}>
                  {u.banned_at ? (
                    <button type="button" className={styles.btn} onClick={() => unban(u)}>
                      {ADMIN.unban}
                    </button>
                  ) : (
                    <button type="button" className={`${styles.btn} ${styles.danger}`} onClick={() => ban(u)}>
                      {ADMIN.ban}
                    </button>
                  )}
                  <button type="button" className={`${styles.btn} ${styles.danger}`} onClick={() => destroy(u)}>
                    {ADMIN.deleteUser}
                  </button>
                </div>
              )}
            </article>
          );
        })}
      </div>
      <ListState loading={list.loading} error={list.error} empty={list.items.length === 0} emptyText={list.loading ? ADMIN.loading : ADMIN.emptyUsers} next={list.next} onMore={list.more} onRetry={list.reload} />
      {dialog}
    </>
  );
}
