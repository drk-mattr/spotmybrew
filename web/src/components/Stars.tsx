"use client";

import { useT } from "@/i18n/client";

// Estrellas de solo lectura: se encienden por piso (4.6 → 4).
export default function Stars({ value, size = 18 }: { value: number | null; size?: number }) {
  const t = useT();
  const v = value ?? 0;
  const lit = Math.min(5, Math.max(0, Math.floor(v)));
  return (
    <span style={{ fontSize: size, letterSpacing: 2, color: "var(--star)" }} role="img" aria-label={t("rate.starsOf5", { value: v.toFixed(1) })}>
      {"★".repeat(lit)}
      <span style={{ color: "var(--star-off)" }}>{"★".repeat(5 - lit)}</span>
    </span>
  );
}
