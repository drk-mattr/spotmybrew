"use client";

import { useT } from "@/i18n/client";
import styles from "./Admin.module.css";

// Fecha y hora: dateTime(iso, t) de @/lib/format.
export { dateTime } from "@/lib/format";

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
  const t = useT();
  if (error)
    return (
      <div className={styles.empty} role="alert">
        <p style={{ margin: "0 0 12px" }}>{error || t("common.failed")}</p>
        <button type="button" className={styles.btn} onClick={onRetry}>
          {t("common.retry")}
        </button>
      </div>
    );
  if (empty) return <p className={styles.empty}>{loading ? t("common.loading") : emptyText}</p>;
  if (next == null) return null;
  return (
    <div className={styles.moreRow}>
      <button type="button" className={styles.btn} disabled={loading} onClick={onMore}>
        {loading ? t("common.loading") : t("common.more")}
      </button>
    </div>
  );
}
