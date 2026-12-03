"use client";

import { ADMIN } from "@/lib/copy";
import styles from "./Admin.module.css";

export const fmtDate = (iso?: string | null) =>
  iso ? new Date(iso).toLocaleString("es-MX", { day: "numeric", month: "short", year: "numeric", hour: "numeric", minute: "2-digit" }) : "";

export function Seg<T extends string>({ value, options, onChange, label }: { value: T; options: { value: T; label: string }[]; onChange: (v: T) => void; label: string }) {
  return (
    <div className={styles.seg} role="group" aria-label={label}>
      {options.map((o) => (
        <button key={o.value} type="button" aria-pressed={value === o.value} onClick={() => onChange(o.value)}>
          {o.label}
        </button>
      ))}
    </div>
  );
}

// Estado de la lista: cargando, error con reintento, vacía y "Ver más".
export function ListState({ loading, error, empty, emptyText, next, onMore, onRetry }: { loading: boolean; error: string | null; empty: boolean; emptyText: string; next: number | null; onMore: () => void; onRetry: () => void }) {
  if (error)
    return (
      <div className={styles.empty} role="alert">
        <p style={{ margin: "0 0 12px" }}>{error || ADMIN.failed}</p>
        <button type="button" className={styles.btn} onClick={onRetry}>
          {ADMIN.retry}
        </button>
      </div>
    );
  if (empty) return <p className={styles.empty}>{loading ? ADMIN.loading : emptyText}</p>;
  if (next == null) return null;
  return (
    <div className={styles.moreRow}>
      <button type="button" className={styles.btn} disabled={loading} onClick={onMore}>
        {loading ? ADMIN.loading : ADMIN.more}
      </button>
    </div>
  );
}
