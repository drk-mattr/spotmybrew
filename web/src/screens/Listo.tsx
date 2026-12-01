import Link from "next/link";
import type { Cafe } from "@/lib/types";
import { calificaciones, plural, rating } from "@/lib/format";
import ShareButton from "@/components/ShareButton";
import { KIND, kindOf } from "@/lib/kinds";

// Pantalla completa naranja con sello rotado "#N LUGARES".
export default function Listo({ cafe, count, mine }: { cafe: Cafe | null; count: number | null; mine: number | null }) {
  return (
    <main className="listo">
      {count != null && (
        <div className="stamp" aria-hidden="true">
          <span className="d" style={{ fontSize: 96, lineHeight: 0.9, letterSpacing: "-0.05em" }}>
            #{count}
          </span>
          <span style={{ fontSize: 13, fontWeight: 800, letterSpacing: "0.12em" }}>{count === 1 ? "LUGAR" : "LUGARES"}</span>
        </div>
      )}
      <span style={{ fontSize: 13, fontWeight: 800, letterSpacing: "0.1em", position: "relative" }}>CALIFICACIÓN PUBLICADA</span>
      <h1 className="h1" style={{ fontSize: 88, lineHeight: 0.85, letterSpacing: "-0.05em", position: "relative" }}>
        ¡Listo!
      </h1>
      {count != null && (
        <p style={{ margin: 0, fontSize: 20, lineHeight: 1.35, fontWeight: 600, maxWidth: 200, position: "relative" }}>
          Ya llevas {plural(count, "lugar", "lugares")} en Tijuana.
        </p>
      )}

      {cafe && (
        <div className="listo-card">
          <div style={{ display: "flex", flexDirection: "column", gap: 4, flex: 1, minWidth: 0 }}>
            <span className="d" style={{ fontSize: 22 }}>
              {cafe.name}
            </span>
            <span style={{ fontSize: 13, color: "var(--muted)" }}>
              {mine != null ? `Tu ${rating(mine)} · promedio` : "Promedio"} de {calificaciones(cafe.checkins_count)}
            </span>
          </div>
          <span className="d" style={{ fontSize: 34, color: "var(--star)" }}>
            {rating(cafe.rating_avg)}
          </span>
        </div>
      )}

      {cafe && (
        <div className="listo-btns">
          <Link className="solid" href={`/cafeterias/${cafe.id}`}>
            Ver {KIND[kindOf(cafe.kind)].noun}
          </Link>
          <ShareButton className="outline" title={`Califiqué ${cafe.name} en SpotMyBrew`} path={`/cafeterias/${cafe.id}`} />
        </div>
      )}
      <Link href="/inicio" style={{ marginTop: cafe ? undefined : "auto", alignSelf: "center", fontSize: 15, fontWeight: 700, padding: 10, textDecoration: "underline", textUnderlineOffset: 4, position: "relative" }}>
        Volver al inicio
      </Link>
    </main>
  );
}
