import Link from "next/link";
import { api } from "@/lib/api";
import { rating } from "@/lib/format";
import type { Cafe } from "@/lib/types";
import ShareButton from "@/components/ShareButton";

export default async function ListoPage({ searchParams }: { searchParams: Promise<{ cafe?: string; n?: string }> }) {
  const { cafe: cafeId, n } = await searchParams;
  const cafe = cafeId ? await api<Cafe>(`/v1/cafes/${encodeURIComponent(cafeId)}`) : null;

  return (
    <main className="page flow" style={{ alignItems: "center", textAlign: "center", paddingTop: 120, gap: 20 }}>
      <div style={{ width: 96, height: 96, borderRadius: 48, background: "var(--accent)", display: "flex", alignItems: "center", justifyContent: "center" }}>
        <svg width="48" height="48" viewBox="0 0 24 24" fill="none" stroke="#120e0b" strokeWidth="2.4" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true">
          <path d="m5 12.5 4.5 4.5L19 7.5" />
        </svg>
      </div>
      <h1 className="title" style={{ fontSize: 34 }}>
        ¡Listo!
      </h1>
      {n && (
        <p className="muted" style={{ margin: 0, fontSize: 17 }}>
          Calificaste tu cafetería número <strong style={{ color: "var(--ink)" }}>{n}</strong>
        </p>
      )}

      {cafe && (
        <div className="card" style={{ width: "100%", flexDirection: "row", justifyContent: "space-between", alignItems: "center", textAlign: "left" }}>
          <div style={{ display: "flex", flexDirection: "column", gap: 4 }}>
            <strong style={{ fontSize: 17 }}>{cafe.name}</strong>
            <span className="muted small">Promedio de {cafe.checkins_count} calificaciones</span>
          </div>
          <span style={{ fontFamily: "var(--display)", fontSize: 26, fontWeight: 700 }}>
            <span style={{ color: "var(--star)" }}>★</span> {rating(cafe.rating_avg)}
          </span>
        </div>
      )}

      <div style={{ width: "100%", marginTop: "auto", display: "flex", flexDirection: "column", gap: 12 }}>
        {cafe && (
          <Link className="btn" href={`/cafeterias/${cafe.id}`}>
            Ver cafetería
          </Link>
        )}
        {cafe && <ShareButton title={`Califiqué ${cafe.name} en SpotMyBrew`} path={`/cafeterias/${cafe.id}`} />}
        <Link className="link-btn" style={{ alignSelf: "center" }} href="/inicio">
          Volver al inicio
        </Link>
      </div>
    </main>
  );
}
