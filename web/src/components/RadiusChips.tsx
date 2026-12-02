import { AREA } from "@/lib/copy";

// Radio de búsqueda: 500 m · 1 km · 2 km · 5 km · 10 km. Elegir uno busca en ese radio.
export default function RadiusChips({ value, active, busy, onPick }: { value: number; active: boolean; busy: boolean; onPick: (m: number) => void }) {
  return (
    <div className="radius-row" role="radiogroup" aria-label={AREA.radiusLegend} data-active={active || undefined} aria-busy={busy}>
      <span className="radius-label" aria-hidden="true">
        Radio
      </span>
      {AREA.radii.map((m) => (
        <button key={m} type="button" role="radio" aria-checked={value === m} className="radius-chip" onClick={() => onPick(m)}>
          {AREA.label(m)}
        </button>
      ))}
    </div>
  );
}
