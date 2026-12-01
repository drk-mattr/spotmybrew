import Link from "next/link";
import { api } from "@/lib/api";
import { rating } from "@/lib/format";
import type { Cafe, Checkin, Page } from "@/lib/types";
import CheckinCard from "@/components/CheckinCard";
import Stars from "@/components/Stars";

export default async function CafeteriaPage({ params }: { params: Promise<{ id: string }> }) {
  const { id } = await params;
  const [cafe, checkins] = await Promise.all([
    api<Cafe>(`/v1/cafes/${encodeURIComponent(id)}`),
    api<Page<Checkin>>(`/v1/cafes/${encodeURIComponent(id)}/checkins`),
  ]);

  const rateQs = new URLSearchParams({ name: cafe.name, cafe_id: String(cafe.id), ...(cafe.address ? { address: cafe.address } : {}) });
  const maps = `https://www.google.com/maps/dir/?api=1&destination=${cafe.lat},${cafe.lng}${cafe.place_id ? `&destination_place_id=${cafe.place_id}` : ""}`;
  const latestPhoto = checkins.items.find((c) => c.photo_url)?.photo_url;

  return (
    <main className="page" style={{ paddingTop: 0 }}>
      <div className="hero" style={latestPhoto ? { backgroundImage: `url(${latestPhoto})`, backgroundSize: "cover", backgroundPosition: "center" } : undefined}>
        <Link href="/explorar" aria-label="Regresar" style={{ margin: "calc(env(safe-area-inset-top) + 16px) 16px auto", width: 44, height: 44, borderRadius: 22, background: "var(--bg)", display: "flex", alignItems: "center", justifyContent: "center", color: "var(--ink)", textDecoration: "none", fontSize: 22 }}>
          ‹
        </Link>
      </div>

      <div style={{ display: "flex", flexDirection: "column", gap: 6 }}>
        <h1 className="title">{cafe.name}</h1>
        {cafe.address && <span className="muted small">{cafe.address}</span>}
      </div>

      <div style={{ display: "flex", alignItems: "center", gap: 12 }}>
        <span style={{ fontFamily: "var(--display)", fontSize: 40, fontWeight: 700 }}>{rating(cafe.rating_avg)}</span>
        <div style={{ display: "flex", flexDirection: "column", gap: 2 }}>
          <Stars value={cafe.rating_avg} />
          <span className="muted small">{cafe.checkins_count} calificaciones</span>
        </div>
      </div>

      <div style={{ display: "grid", gridTemplateColumns: "repeat(2, minmax(0, 1fr))", gap: 10 }}>
        <Link className="btn" style={{ height: 52 }} href={`/calificar/estrellas?${rateQs}`}>
          Calificar aquí
        </Link>
        <a className="btn secondary" style={{ height: 52 }} href={maps} target="_blank" rel="noreferrer">
          Cómo llegar
        </a>
      </div>

      <span className="label" style={{ marginTop: 4 }}>
        Check-ins recientes
      </span>
      {checkins.items.length === 0 ? <p className="muted">Nadie la ha calificado todavía.</p> : checkins.items.map((c) => <CheckinCard key={c.id} checkin={c} showCafe={false} />)}
    </main>
  );
}
