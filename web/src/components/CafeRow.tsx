import Link from "next/link";
import { distance, rating } from "@/lib/format";
import type { Cafe } from "@/lib/types";

export default function CafeRow({ cafe, rank }: { cafe: Cafe; rank?: number }) {
  return (
    <Link href={`/cafeterias/${cafe.id}`} className="row">
      {rank != null && <span className="rank">{rank}</span>}
      <div className="row-main">
        <span className="row-name">{cafe.name}</span>
        <span className="muted small">{[`${cafe.checkins_count} calificaciones`, distance(cafe.distance_m)].filter(Boolean).join(" · ")}</span>
      </div>
      <strong>
        <span style={{ color: "var(--star)" }}>★</span> {rating(cafe.rating_avg)}
      </strong>
    </Link>
  );
}
