export default function Stars({ value, size = 20 }: { value: number | null; size?: number }) {
  const v = value ?? 0;
  const full = Math.round(v);
  return (
    <span className="stars" style={{ fontSize: size }} role="img" aria-label={`${v.toFixed(1)} de 5 estrellas`}>
      {"★".repeat(full)}
      <span className="off">{"★".repeat(5 - full)}</span>
    </span>
  );
}
