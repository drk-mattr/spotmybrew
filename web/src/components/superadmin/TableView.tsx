"use client";

import { useCallback, useEffect, useState } from "react";
import { useT } from "@/i18n/client";
import type { MessageKey } from "@/i18n/translate";
import { clientApi } from "@/lib/client";
import type { SuperPage, SuperRow, SuperTable } from "@/lib/types";
import { toast } from "../safety/Toaster";
import DataTable from "./DataTable";
import UserActions from "./UserActions";
import { label, sortsFor } from "./data";
import { useConfirm } from "./useConfirm";
import admin from "../admin/Admin.module.css";
import styles from "./Super.module.css";

// Contrato v7 (privacidad): de conversaciones solo metadatos. Si el API llegara a mandar contenido
// (título, texto de mensajes, media), aquí no se pinta. (La media de stories solo llega si tiene reportes.)
const privateTables = new Set<SuperTable>(["conversations"]);
const CONTENT_KEY = /^(title|body|text|photo_url|video_url|poster_url|media_url|avatar_url|last_message|messages)$/;
function stripContent(row: SuperRow): SuperRow {
  return Object.fromEntries(Object.entries(row).filter(([k]) => !CONTENT_KEY.test(k))) as SuperRow;
}

// Cursor de la siguiente página: next_before (id/fecha) o next_cursor (opaco).
const nextOf = (p: SuperPage): Record<string, string> | null => (p.next_cursor != null ? { cursor: String(p.next_cursor) } : p.next_before != null ? { before: String(p.next_before) } : null);

// Una tabla del superadmin: búsqueda (con espera), orden, "Ver más" y acciones por fila (usuarios, sesiones, comentarios).
export default function TableView({ table }: { table: SuperTable }) {
  const t = useT();
  const [q, setQ] = useState("");
  const [query, setQuery] = useState("");
  const [sort, setSort] = useState(sortsFor(table)[0]);
  const [apiSorts, setApiSorts] = useState<string[] | null>(null);
  const [rows, setRows] = useState<SuperRow[]>([]);
  const [next, setNext] = useState<Record<string, string> | null>(null);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);
  const [nonce, setNonce] = useState(0);
  const [ask, dialog] = useConfirm();

  useEffect(() => {
    const id = setTimeout(() => setQuery(q.trim()), 300);
    return () => clearTimeout(id);
  }, [q]);

  const path = useCallback(
    (extra: Record<string, string> = {}) => {
      const qs = new URLSearchParams({ ...(query ? { q: query } : {}), sort, ...extra });
      return `/superadmin/${table}?${qs}`;
    },
    [table, query, sort],
  );

  useEffect(() => {
    let alive = true;
    const id = setTimeout(async () => {
      setLoading(true);
      setError(null);
      try {
        const page = await clientApi<SuperPage>(path());
        if (!alive) return;
        setRows(page.items ?? []);
        setNext(nextOf(page));
        if (Array.isArray(page.sorts) && page.sorts.length) setApiSorts(page.sorts);
      } catch (e) {
        if (!alive) return;
        setRows([]);
        setNext(null);
        setError(e instanceof Error && e.message ? e.message : t("common.failed"));
      } finally {
        if (alive) setLoading(false);
      }
    }, 0);
    return () => {
      alive = false;
      clearTimeout(id);
    };
  }, [path, nonce, t]);

  async function more() {
    if (!next) return;
    setLoading(true);
    try {
      const page = await clientApi<SuperPage>(path(next));
      setRows((s) => [...s, ...(page.items ?? []).filter((r) => r.id == null || !s.some((x) => x.id === r.id))]);
      setNext(nextOf(page));
    } catch (e) {
      toast(e instanceof Error && e.message ? e.message : t("common.failed"));
    } finally {
      setLoading(false);
    }
  }

  const patch = (id: unknown, p: Partial<SuperRow>) => setRows((s) => s.map((r) => (r.id === id ? { ...r, ...p } : r)));
  const drop = (id: unknown) => setRows((s) => s.filter((r) => r.id !== id));

  const actions =
    table === "users"
      ? (row: SuperRow) => <UserActions user={row} ask={ask} compact onChange={(p) => patch(row.id, p)} onDeleted={() => drop(row.id)} />
      : table === "sessions"
        ? (row: SuperRow) => (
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
                    drop(row.id);
                    toast(t("superadmin.sessionClosed"));
                  },
                })
              }
            >
              {t("superadmin.closeSession")}
            </button>
          )
        : table === "comments"
          ? (row: SuperRow) => (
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
                      drop(row.id);
                      toast(t("superadmin.commentDeleted"));
                    },
                  })
                }
              >
                {t("common.delete")}
              </button>
            )
          : undefined;

  const tableName = label(t, "tables", table);

  return (
    <section className={styles.section} aria-label={tableName}>
      <div className={admin.bar}>
        <input
          type="search"
          className={admin.search}
          value={q}
          onChange={(e) => setQ(e.target.value)}
          placeholder={t("superadmin.search")}
          aria-label={t("superadmin.search")}
        />
        <label className="sr-only" htmlFor={`sort-${table}`}>
          {t("superadmin.sort")}
        </label>
        <select id={`sort-${table}`} className={styles.select} value={sort} onChange={(e) => setSort(e.target.value)}>
          {(apiSorts ?? sortsFor(table)).map((s) => (
            <option key={s} value={s}>
              {t.raw<string | undefined>(`superadmin.sorts.${s}` as MessageKey) ?? s}
            </option>
          ))}
        </select>
        <button type="button" className={admin.btn} onClick={() => setNonce((n) => n + 1)} disabled={loading}>
          {t("superadmin.refresh")}
        </button>
      </div>

      {error ? (
        <div className={styles.empty} role="alert">
          <p style={{ margin: "0 0 12px" }}>{error}</p>
          <button type="button" className={admin.btn} onClick={() => setNonce((n) => n + 1)}>
            {t("common.retry")}
          </button>
        </div>
      ) : rows.length === 0 ? (
        <p className={styles.empty}>{loading ? t("common.loading") : query ? t("superadmin.noMatch", { q: query }) : t("superadmin.empty")}</p>
      ) : (
        <DataTable rows={privateTables.has(table) ? rows.map(stripContent) : rows} userTable={table === "users"} actions={actions} caption={tableName} />
      )}

      {next && rows.length > 0 && !error && (
        <div className={admin.moreRow}>
          <button type="button" className={admin.btn} disabled={loading} onClick={more}>
            {loading ? t("common.loading") : t("common.more")}
          </button>
        </div>
      )}
      {dialog}
    </section>
  );
}
