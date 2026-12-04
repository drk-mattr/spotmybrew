import type { Point } from "./data";
import styles from "./Super.module.css";

const W = 600;
const H = 150;
const PAD_TOP = 14;

// Barras por día en SVG (sin librerías, corre igual en Workers). Tooltip nativo con <title>.
// `fmt`: fecha corta ya en el idioma ("3 dic"); `num`: número con separadores.
export default function BarChart({ title, points, fmt, num, totalLabel }: { title: string; points: Point[]; fmt: (d: string) => string; num: (n: number) => string; totalLabel: string }) {
  const max = Math.max(1, ...points.map((p) => p.value));
  const total = points.reduce((s, p) => s + p.value, 0);
  const step = W / Math.max(1, points.length);
  const gap = Math.min(4, step * 0.25);

  return (
    <figure className={styles.chart} style={{ margin: 0 }}>
      <div className={styles.chartHead}>
        <h3>{title}</h3>
        <b title={totalLabel}>{num(total)}</b>
      </div>
      <svg viewBox={`0 0 ${W} ${H + 2}`} role="img" aria-label={`${title}: ${num(total)}`}>
        <line x1="0" x2={W} y1={PAD_TOP} y2={PAD_TOP} stroke="var(--line)" strokeDasharray="3 5" />
        <text x="2" y={PAD_TOP - 4} fill="var(--muted)" fontSize="11">
          {num(max)}
        </text>
        {points.map((p, i) => {
          const h = (p.value / max) * (H - PAD_TOP);
          return (
            <rect key={p.date} className={styles.barRect} x={i * step + gap / 2} y={H - h} width={Math.max(1, step - gap)} height={Math.max(p.value > 0 ? 2 : 0, h)} rx={Math.min(3, step / 4)}>
              <title>{`${fmt(p.date)}: ${num(p.value)}`}</title>
            </rect>
          );
        })}
        <line x1="0" x2={W} y1={H + 1} y2={H + 1} stroke="var(--line)" />
      </svg>
      <figcaption className={styles.axis}>
        <span>{points[0] ? fmt(points[0].date) : ""}</span>
        <span>{points.length > 1 ? fmt(points[points.length - 1].date) : ""}</span>
      </figcaption>
    </figure>
  );
}
