"use client";

import Link from "next/link";
import { useState } from "react";
import { useT } from "@/i18n/client";
import { clientApi } from "@/lib/client";
import type { BlockedEntry, BlocksPage } from "@/lib/types";
import Avatar from "../Avatar";
import { Back } from "../Icons";
import LockBadge from "../people/LockBadge";
import { toast } from "../safety/Toaster";
import styles from "./Settings.module.css";

// Lista de cuentas bloqueadas (GET /v1/me/blocks, de 30 en 30 con `before`). Desbloquear: DELETE /v1/users/:u/block;
// la fila se queda con "Bloquear" por si fue un error.
export default function BlockedList({ initial }: { initial: BlocksPage }) {
  const t = useT();
  const [items, setItems] = useState<BlockedEntry[]>(initial.items ?? []);
  const [before, setBefore] = useState<number | null>(initial.next_before ?? null);
  const [loading, setLoading] = useState(false);
  const [unblocked, setUnblocked] = useState<Set<number>>(new Set());
  const [busy, setBusy] = useState<number | null>(null);

  async function more() {
    if (before == null) return;
    setLoading(true);
    try {
      const page = await clientApi<BlocksPage>(`/me/blocks?before=${before}`);
      setItems((s) => [...s, ...(page.items ?? []).filter((b) => !s.some((x) => x.user.id === b.user.id))]);
      setBefore(page.next_before ?? null);
    } catch (e) {
      toast(e instanceof Error && e.message ? e.message : t("common.failed"));
    } finally {
      setLoading(false);
    }
  }

  async function toggle(entry: BlockedEntry) {
    const username = entry.user.username;
    if (!username) return;
    const block = unblocked.has(entry.user.id);
    setBusy(entry.user.id);
    try {
      await clientApi(`/users/${encodeURIComponent(username)}/block`, { method: block ? "POST" : "DELETE" });
      setUnblocked((s) => {
        const next = new Set(s);
        if (block) next.delete(entry.user.id);
        else next.add(entry.user.id);
        return next;
      });
      toast(block ? t("safety.blockedToast", { user: username }) : t("safety.unblockedToast", { user: username }));
    } catch (e) {
      toast(e instanceof Error && e.message ? e.message : t("common.tryAgain"));
    } finally {
      setBusy(null);
    }
  }

  return (
    <main className={styles.page}>
      <div className={styles.head}>
        <Link href="/configuracion" className={styles.back} aria-label={t("settings.back")}>
          <Back />
        </Link>
        <h1 className={styles.title} style={{ fontSize: 32 }}>
          {t("settings.blockedTitle")}
        </h1>
      </div>
      <p className={styles.sub} style={{ margin: 0 }}>
        {t("settings.blockedLead")}
      </p>

      <div className={styles.card}>
        {items.length === 0 ? (
          <p className={styles.empty}>{t("settings.blockedEmpty")}</p>
        ) : (
          items.map((entry) => {
            const u = entry.user;
            const off = unblocked.has(u.id);
            const name = u.display_name || (u.username ? `@${u.username}` : t("common.someone"));
            return (
              <div key={u.id} className={styles.person}>
                <Link href={u.username ? `/u/${u.username}` : "#"}>
                  <Avatar user={u} size={44} />
                  <span className={styles.personText}>
                    <b>
                      {name}
                      {u.private && <LockBadge />}
                    </b>
                    <span>
                      {u.username ? `@${u.username}` : ""}
                      {entry.blocked_at && !off ? ` · ${t("settings.blockedSince", { date: t.date(entry.blocked_at, { day: "numeric", month: "short", year: "numeric" }) })}` : ""}
                    </span>
                  </span>
                </Link>
                {u.username && (
                  <button type="button" className={off ? styles.actionBtn : `${styles.actionBtn} ${styles.on}`} disabled={busy === u.id} onClick={() => toggle(entry)}>
                    {off ? t("safety.block") : t("safety.unblock")}
                  </button>
                )}
              </div>
            );
          })
        )}
      </div>
      {before != null && (
        <button type="button" className="btn dark" onClick={more} disabled={loading}>
          {loading ? t("common.loading") : t("common.more")}
        </button>
      )}
    </main>
  );
}
