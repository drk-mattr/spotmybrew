import Link from "next/link";
import type { Checkin } from "@/lib/types";
import { rating, timeAgo } from "@/lib/format";
import Avatar from "./Avatar";
import Stars from "./Stars";

export default function CheckinCard({ checkin, showCafe = true }: { checkin: Checkin; showCafe?: boolean }) {
  const who = checkin.user.username ? `@${checkin.user.username}` : "Alguien";

  return (
    <article className="card">
      <div style={{ display: "flex", gap: 12, alignItems: "center" }}>
        <Avatar user={checkin.user} />
        <div style={{ display: "flex", flexDirection: "column", gap: 2, minWidth: 0 }}>
          <span style={{ fontSize: 15 }}>
            {checkin.user.username ? (
              <Link href={`/u/${checkin.user.username}`} style={{ color: "inherit", fontWeight: 700, textDecoration: "none" }}>
                {who}
              </Link>
            ) : (
              <strong>{who}</strong>
            )}
            {showCafe && (
              <>
                {" calificó "}
                <Link href={`/cafeterias/${checkin.cafe.id}`} style={{ fontWeight: 600, textDecoration: "none" }}>
                  {checkin.cafe.name}
                </Link>
              </>
            )}
          </span>
          <span className="muted small">
            {timeAgo(checkin.created_at)}
            {checkin.drink ? ` · ${checkin.drink}` : ""}
          </span>
        </div>
      </div>
      <div style={{ display: "flex", alignItems: "center", gap: 8 }}>
        <Stars value={checkin.rating} />
        <strong>{rating(checkin.rating)}</strong>
      </div>
      {checkin.photo_url && (
        // eslint-disable-next-line @next/next/no-img-element
        <img className="photo" src={checkin.photo_url} alt={`Foto en ${checkin.cafe.name}`} loading="lazy" />
      )}
      {checkin.note && <p style={{ margin: 0, fontSize: 15, lineHeight: 1.45 }}>{checkin.note}</p>}
    </article>
  );
}
