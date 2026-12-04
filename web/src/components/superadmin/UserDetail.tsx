"use client";

import Link from "next/link";
import { useRouter } from "next/navigation";
import { useState } from "react";
import { useT } from "@/i18n/client";
import { clientApi } from "@/lib/client";
import type { SuperRow, SuperUserDetail } from "@/lib/types";
import Avatar from "../Avatar";
import { toast } from "../safety/Toaster";
import DataTable from "./DataTable";
import UserActions from "./UserActions";
import { cellText, flatten, label } from "./data";
import { useConfirm } from "./useConfirm";
import admin from "../admin/Admin.module.css";
import styles from "./Super.module.css";

const isObj = (v: unknown): v is Record<string, unknown> => v != null && typeof v === "object" && !Array.isArray(v);
const ORDER = ["devices", "sessions", "checkins", "comments", "reposts", "reports_made", "reports_received", "admin_actions"];

// Detalle de un usuario (GET /v1/superadmin/users/:id): perfil con todos sus campos, acciones y cada lista relacionada.
export default function UserDetail({ detail }: { detail: SuperUserDetail }) {
  const t = useT();
  const router = useRouter();
  const [ask, dialog] = useConfirm();
  const base = isObj(detail.user) ? detail.user : detail;
  const [user, setUser] = useState<SuperRow>(() => Object.fromEntries(Object.entries(base).filter(([, v]) => !Array.isArray(v))) as SuperRow);
  // Listas: las de la raíz y las que vengan dentro de `user` o de `reports: { made, received }`.
  const [lists, setLists] = useState<[string, SuperRow[]][]>(() => {
    const found = new Map<string, SuperRow[]>();
    for (const src of [detail, base]) for (const [k, v] of Object.entries(src)) if (Array.isArray(v)) found.set(k, v as SuperRow[]);
    if (isObj(detail.reports)) for (const [k, v] of Object.entries(detail.reports)) if (Array.isArray(v)) found.set(`reports_${k}`, v as SuperRow[]);
    const order = (k: string) => ORDER.indexOf(k) + 1 || 99;
    return [...found.entries()].sort((a, b) => order(a[0]) - order(b[0]));
  });

  const drop = (list: string, id: unknown) => setLists((s) => s.map(([k, rows]) => [k, k === list ? rows.filter((r) => r.id !== id) : rows]));
  const flat = flatten(user);
  const username = typeof user.username === "string" ? user.username : null;

  const sessionAction = (row: SuperRow) => (
    <button
      type="button"
      className={`${admin.btn} ${admin.danger}`}
      onClick={() =>
        ask({
          title: t("superadmin.closeSessionTitle"),
          lead: t("superadmin.closeSessionLead"),
          action: t("superadmin.closeSession"),
          run: async () => {
            await clientApi(`/superadmin/sessions/${row.id}`, { method: "DELETE" });
            drop("sessions", row.id);
            toast(t("superadmin.sessionClosed"));
          },
        })
      }
    >
      {t("superadmin.closeSession")}
    </button>
  );
  const commentAction = (row: SuperRow) => (
    <button
      type="button"
      className={`${admin.btn} ${admin.danger}`}
      onClick={() =>
        ask({
          title: t("admin.removeCommentTitle"),
          lead: typeof row.body === "string" ? `“${row.body.slice(0, 160)}”` : undefined,
          action: t("common.delete"),
          run: async () => {
            await clientApi(`/superadmin/comments/${row.id}`, { method: "DELETE" });
            drop("comments", row.id);
            toast(t("superadmin.commentDeleted"));
          },
        })
      }
    >
      {t("common.delete")}
    </button>
  );

  return (
    <>
      <Link href="/superadmin?tab=users" className={styles.back}>
        ← {t("superadmin.backToUsers")}
      </Link>
      <section className={styles.profile}>
        <Avatar user={{ username, display_name: (user.display_name as string | null) ?? null, avatar_url: user.avatar_url as string | undefined }} size={72} />
        <div className={styles.profileMain}>
          <h2>{(user.display_name as string) || (username ? `@${username}` : `#${user.id}`)}</h2>
          <div className={admin.line}>
            {username && <Link href={`/u/${username}`}>@{username}</Link>}
            {Boolean(user.superadmin) && <span className={`${admin.tag} ${admin.amber}`}>{t("superadmin.superTag")}</span>}
            {Boolean(user.admin) && <span className={`${admin.tag} ${admin.green}`}>{t("admin.adminTag")}</span>}
            {Boolean(user.banned_at) && <span className={`${admin.tag} ${admin.red}`}>{t("admin.bannedTag")}</span>}
          </div>
          <dl className={styles.fields}>
            {Object.entries(flat).map(([k, v]) => (
              <div key={k} style={{ display: "contents" }}>
                <dt>{k}</dt>
                <dd>{cellText(t, k, v)}</dd>
              </div>
            ))}
          </dl>
        </div>
        <div className={admin.actions}>
          <UserActions
            user={user}
            ask={ask}
            onChange={(p) => setUser((u) => ({ ...u, ...p }))}
            onDeleted={() => {
              router.push("/superadmin?tab=users");
              router.refresh();
            }}
          />
        </div>
      </section>

      {lists.map(([k, rows]) => (
        <section key={k} className={styles.section}>
          <h2>
            {label(t, "tables", k)} · {t.n(rows.length)}
          </h2>
          {rows.length ? (
            <DataTable rows={rows} caption={label(t, "tables", k)} actions={k === "sessions" ? sessionAction : k === "comments" ? commentAction : undefined} />
          ) : (
            <p className={styles.empty}>{t("superadmin.empty")}</p>
          )}
        </section>
      ))}
      {dialog}
    </>
  );
}
