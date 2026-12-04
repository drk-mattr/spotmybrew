"use client";

import { AREA_RADII, radiusLabel } from "@/lib/copy";
import { useT } from "@/i18n/client";

// Radio de búsqueda: 500 m · 1 km · 2 km · 5 km · 10 km. Elegir uno busca en ese radio.
export default function RadiusChips({ value, active, busy, onPick }: { value: number; active: boolean; busy: boolean; onPick: (m: number) => void }) {
  const t = useT();
  return (
    <div className="radius-row" role="radiogroup" aria-label={t("area.radiusLegend")} data-active={active || undefined} aria-busy={busy}>
      <span className="radius-label" aria-hidden="true">
        {t("map.radius")}
      </span>
      {AREA_RADII.map((m) => (
        <button key={m} type="button" role="radio" aria-checked={value === m} className="radius-chip" onClick={() => onPick(m)}>
          {radiusLabel(m)}
        </button>
      ))}
    </div>
  );
}
