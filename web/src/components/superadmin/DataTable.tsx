"use client";

import Link from "next/link";
import type { ReactNode } from "react";
import { useT } from "@/i18n/client";
import type { SuperRow } from "@/lib/types";
import { cellText, columnsOf, flatten, label } from "./data";
import styles from "./Super.module.css";

// Llaves que apuntan a un usuario → link a su detalle en el superadmin.
const USER_KEYS = new Set(["user_id", "user.id", "actor_id", "actor.id", "reporter.id", "reporter_id", "follower.id", "followed.id", "admin.id", "admin_id", "target_user_id"]);
const USERNAME_KEYS: Record<string, string> = { "user.username": "user.id", "actor.username": "actor.id", "reporter.username": "reporter.id", "follower.username": "follower.id", "followed.username": "followed.id", "admin.username": "admin.id" };

// Tabla genérica: columnas = unión de llaves (objetos aplanados a user.username…); scroll horizontal en pantallas chicas.
// `userTable`: filas que son usuarios (id y username llevan a su detalle).
export default function DataTable({ rows, userTable = false, actions, caption }: { rows: SuperRow[]; userTable?: boolean; actions?: (row: SuperRow) => ReactNode; caption?: string }) {
  const t = useT();
  const flat = rows.map((r) => flatten(r));
  const cols = columnsOf(flat);

  function cell(row: Record<string, unknown>, key: string) {
    const v = row[key];
    const text = cellText(t, key, v);
    let href: string | null = null;
    if (v != null && v !== "") {
      if (userTable && (key === "id" || key === "username")) href = row.id != null ? `/superadmin/usuarios/${row.id}` : null;
      else if (USER_KEYS.has(key)) href = `/superadmin/usuarios/${v}`;
      else if (USERNAME_KEYS[key] && row[USERNAME_KEYS[key]] != null) href = `/superadmin/usuarios/${row[USERNAME_KEYS[key]]}`;
    }
    const long = text.length > 40;
    const content = long ? <span className={styles.cellText} title={text}>{text}</span> : text;
    return href ? <Link href={href}>{content}</Link> : text === "—" ? <span className={styles.muted}>—</span> : content;
  }

  if (!rows.length) return null;

  return (
    <div className={styles.scroll}>
      <table className={styles.table}>
        {caption && <caption className="sr-only">{caption}</caption>}
        <thead>
          <tr>
            {actions && <th scope="col">{t("superadmin.actions")}</th>}
            {cols.map((c) => (
              <th key={c} scope="col">
                {label(t, "columns", c)}
              </th>
            ))}
          </tr>
        </thead>
        <tbody>
          {flat.map((row, i) => (
            <tr key={String(rows[i].id ?? i)}>
              {actions && (
                <td>
                  <div className={styles.rowActions}>{actions(rows[i])}</div>
                </td>
              )}
              {cols.map((c) => (
                <td key={c}>{cell(row, c)}</td>
              ))}
            </tr>
          ))}
        </tbody>
      </table>
    </div>
  );
}
