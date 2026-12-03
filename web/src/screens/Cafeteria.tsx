import Link from "next/link";
import type { Cafe, Checkin, Drink, Page } from "@/lib/types";
import { KIND, kindOf } from "@/lib/kinds";
import { loginHref, rateHref } from "@/lib/links";
import KindIcon from "@/components/KindIcon";
import MiniMap from "@/components/MiniMap";
import PhotoGrid from "@/components/PhotoGrid";
import DrinkMenu from "@/components/DrinkMenu";
import { calificaciones, rating } from "@/lib/format";
import Avatar from "@/components/Avatar";
import Distance from "@/components/Distance";
import Stars from "@/components/Stars";
import { Back, Pin } from "@/components/Icons";
import CheckinMenu from "@/components/safety/CheckinMenu";
import LikeButton from "@/components/LikeButton";
import ScrollTo from "@/components/ScrollTo";
import FavButton from "@/components/FavButton";
import { HOME, OWNER } from "@/lib/copy";
import ClaimPlace from "@/components/owner/ClaimPlace";
import EditPlace from "@/components/owner/EditPlace";
import PlaceDetails, { Verified } from "@/components/owner/PlaceDetails";

// Pública: sin sesión, "Calificar aquí" pasa por /entrar y regresa al flujo.
export default function Cafeteria({
  cafe,
  checkins,
  drinks = [],
  highlight,
  loggedIn = true,
  viewerId,
  focus,
  admin = false,
}: {
  cafe: Cafe;
  checkins: Page<Checkin>;
  drinks?: Drink[];
  highlight?: string;
  loggedIn?: boolean;
  viewerId?: number | null;
  // Check-in a resaltar (viene de una notificación de like).
  focus?: number;
  // Quien ve es admin (contrato v5): borrar lugar y check-ins.
  admin?: boolean;
}) {
  const kind = kindOf(cafe.kind);
  const rate = rateHref({ ...cafe, kind });
  const maps = `https://www.google.com/maps/dir/?api=1&destination=${cafe.lat},${cafe.lng}${cafe.place_id ? `&destination_place_id=${cafe.place_id}` : ""}`;
  const photo = cafe.photo_url ?? checkins.items.find((c) => c.photo_url)?.photo_url;
  const viewer = loggedIn && viewerId != null ? { id: viewerId, username: null } : null;

  return (
    <main>
      <div className={photo ? "cafe-hero" : "cafe-hero no-photo"} style={{ ["--k" as string]: KIND[kind].color }}>
        {/* eslint-disable-next-line @next/next/no-img-element */}
        {photo && <img src={photo} alt={`Foto de ${cafe.name}`} />}
        <Link href="/" aria-label="Regresar al mapa" className="circle back">
          <Back />
        </Link>
        {cafe.rank != null && <span className="rank-chip">{HOME.rankIn(cafe.rank, cafe.city_name)}</span>}
        {!photo && (
          <span className="cafe-hero-icon" style={{ color: KIND[kind].color }}>
            <KindIcon kind={kind} size={64} width={1.6} />
          </span>
        )}
      </div>

      <div className="cafe-sheet wrap cafe-grid">
        <section className="cafe-info">
        <div style={{ display: "flex", flexDirection: "column", gap: 6 }}>
          <span className="kind-tag" style={{ ["--k" as string]: KIND[kind].color }}>
            <KindIcon kind={kind} size={13} width={2.4} />
            {KIND[kind].label}
          </span>
          <h1 className="h1" style={{ fontSize: 38, lineHeight: 0.95 }}>
            {cafe.name}
          </h1>
          <span style={{ fontSize: 14, color: "var(--muted)" }}>
            {cafe.address}
            <Distance to={{ lat: cafe.lat, lng: cafe.lng }} known={cafe.distance_m} prefix={cafe.address ? " · a " : "a "} suffix=" de ti" />
          </span>
          <Verified cafe={cafe} />
        </div>

        <PlaceDetails cafe={cafe} />

        <div style={{ display: "flex", alignItems: "center", gap: 14 }}>
          <span className="d" style={{ fontSize: 56, lineHeight: 0.9, letterSpacing: "-0.04em", color: "var(--star)" }}>
            {rating(cafe.rating_avg)}
          </span>
          <div style={{ display: "flex", flexDirection: "column", gap: 2 }}>
            <Stars value={cafe.rating_avg} />
            <span style={{ fontSize: 13, color: "var(--muted)" }}>{calificaciones(cafe.checkins_count)}</span>
          </div>
        </div>

        <div className="cafe-actions">
          <Link href={loggedIn ? rate : loginHref(rate)} style={{ background: "var(--accent)", color: "var(--on-accent)", fontWeight: 700 }}>
            Calificar aquí
          </Link>
          <a href={maps} target="_blank" rel="noreferrer" style={{ background: "var(--card)", color: "var(--ink)", fontWeight: 600 }}>
            <Pin />
            Ir
          </a>
          <FavButton type="cafe" id={cafe.id} favorited={cafe.favorited} loggedIn={loggedIn} variant="label" />
        </div>

        {(cafe.can_edit || admin) && <EditPlace cafe={cafe} admin={admin} />}

        <DrinkMenu cafeId={cafe.id} drinks={drinks} rateBase={rate} loggedIn={loggedIn} highlight={highlight} />

        <div className="cafe-map">
          <MiniMap points={[{ id: cafe.id, kind, name: cafe.name, lat: cafe.lat, lng: cafe.lng, rating_avg: cafe.rating_avg }]} zoom={15} />
        </div>

        {!cafe.claimed && !cafe.owner && !cafe.can_edit && <ClaimPlace cafe={cafe} loggedIn={loggedIn} myClaim={cafe.my_claim} />}
        </section>

        <section className="cafe-reviews">
        <PhotoGrid
          title="FOTOS"
          max={5}
          photos={checkins.items
            .filter((c) => c.photo_url)
            .map((c) => ({
              src: c.photo_url!,
              alt: `Foto de ${c.user.username ? `@${c.user.username}` : "alguien"} en ${cafe.name}`,
              caption: [c.user.username && `@${c.user.username}`, `★ ${rating(c.rating)}`, c.drink].filter(Boolean).join(" · "),
              href: c.user.username ? `/u/${c.user.username}` : undefined,
              like: { checkinId: c.id, count: c.likes_count, liked: c.liked, viewer },
            }))}
        />
        {focus != null && <ScrollTo id={`checkin-${focus}`} />}
        <span className="eyebrow" style={{ marginTop: 4 }}>
          LO QUE DICE LA GENTE
        </span>
        {checkins.items.length === 0 ? (
          <p className="muted" style={{ margin: 0, fontSize: 14 }}>
            Nadie lo ha calificado todavía.
          </p>
        ) : (
          checkins.items.map((c) => (
            <div key={c.id} id={`checkin-${c.id}`} className="review" data-highlight={c.id === focus || undefined}>
              <Avatar user={c.user} size={36} />
              <div className="review-main">
                <span className="review-line">
                  {c.user.username ? <Link href={`/u/${c.user.username}`}>@{c.user.username}</Link> : <strong>Alguien</strong>}{" "}
                  {cafe.owner != null && c.user.id === cafe.owner.id && <span className="owner-badge">{OWNER.badge}</span>}{" "}
                  <span style={{ color: "var(--star)", fontWeight: 700 }}>★ {rating(c.rating)}</span>
                  {c.drink && <span style={{ color: "var(--muted)" }}> · {c.drink}</span>}
                </span>
                {c.note && <span className="review-note">{c.note}</span>}
              </div>
              <LikeButton checkinId={c.id} count={c.likes_count} liked={c.liked} viewer={viewer} />
              <CheckinMenu checkinId={c.id} authorId={c.user.id} viewerId={loggedIn ? viewerId : null} admin={admin} />
            </div>
          ))
        )}
        </section>
      </div>
    </main>
  );
}
