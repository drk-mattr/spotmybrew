import Link from "next/link";
import type { Cafe, Checkin, Drink, Page } from "@/lib/types";
import { KIND, kindLabel, kindOf } from "@/lib/kinds";
import { checkinHref, loginHref, rateHref } from "@/lib/links";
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
import RepostButton from "@/components/RepostButton";
import CommentsButton from "@/components/comments/CommentsButton";
import ScrollTo from "@/components/ScrollTo";
import FavButton from "@/components/FavButton";
import { getT } from "@/i18n/server";
import ClaimPlace from "@/components/owner/ClaimPlace";
import EditPlace from "@/components/owner/EditPlace";
import PlaceDetails, { Verified } from "@/components/owner/PlaceDetails";

// Pública: sin sesión, "Calificar aquí" pasa por /entrar y regresa al flujo.
export default async function Cafeteria({
  cafe,
  checkins,
  drinks = [],
  highlight,
  loggedIn = true,
  viewerId,
  focus,
  openComments = false,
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
  // Abrir los comentarios del check-in `focus` (notificación de comentario).
  openComments?: boolean;
  // Quien ve es admin (contrato v5): borrar lugar y check-ins.
  admin?: boolean;
}) {
  const t = await getT();
  const kind = kindOf(cafe.kind);
  const rate = rateHref({ ...cafe, kind });
  const focused = focus != null ? checkins.items.find((c) => c.id === focus) : undefined;
  const focusAnchor = focused ? (focused.public_id ?? focused.id) : null;
  const maps = `https://www.google.com/maps/dir/?api=1&destination=${cafe.lat},${cafe.lng}${cafe.place_id ? `&destination_place_id=${cafe.place_id}` : ""}`;
  const photo = cafe.photo_url ?? checkins.items.find((c) => c.photo_url)?.photo_url;
  const viewer = loggedIn && viewerId != null ? { id: viewerId, username: null } : null;

  return (
    <main>
      <div className={photo ? "cafe-hero" : "cafe-hero no-photo"} style={{ ["--k" as string]: KIND[kind].color }}>
        {/* eslint-disable-next-line @next/next/no-img-element */}
        {photo && <img src={photo} alt={t("place.photoOf", { name: cafe.name })} />}
        <Link href="/" aria-label={t("place.backToMap")} className="circle back">
          <Back />
        </Link>
        {cafe.rank != null && <span className="rank-chip">{cafe.city_name ? t("home.rankIn", { rank: cafe.rank, city: cafe.city_name.toUpperCase() }) : `#${cafe.rank}`}</span>}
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
            {kindLabel(t, kind)}
          </span>
          <h1 className="h1" style={{ fontSize: 38, lineHeight: 0.95 }}>
            {cafe.name}
          </h1>
          {cafe.handle && <span style={{ fontSize: 14, fontWeight: 600, color: "var(--accent)" }}>@{cafe.handle}</span>}
          <span style={{ fontSize: 14, color: "var(--muted)" }}>
            {cafe.address}
            <Distance to={{ lat: cafe.lat, lng: cafe.lng }} known={cafe.distance_m} prefix={cafe.address ? ` · ${t("place.distancePrefix")}` : t("place.distancePrefix")} suffix={t("place.distanceSuffix")} />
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
            <span style={{ fontSize: 13, color: "var(--muted)" }}>{calificaciones(cafe.checkins_count, t)}</span>
          </div>
        </div>

        <div className="cafe-actions">
          <Link href={loggedIn ? rate : loginHref(rate)} style={{ background: "var(--accent)", color: "var(--on-accent)", fontWeight: 700 }}>
            {t("home.rateHere")}
          </Link>
          <a href={maps} target="_blank" rel="noreferrer" style={{ background: "var(--card)", color: "var(--ink)", fontWeight: 600 }}>
            <Pin />
            {t("place.go")}
          </a>
          <FavButton type="cafe" id={cafe.id} favorited={cafe.favorited} loggedIn={loggedIn} variant="label" />
        </div>

        {(cafe.can_edit || admin) && <EditPlace cafe={cafe} admin={admin} />}

        <DrinkMenu cafeRef={cafe.slug ?? String(cafe.id)} drinks={drinks} rateBase={rate} loggedIn={loggedIn} highlight={highlight} />

        <div className="cafe-map">
          <MiniMap points={[{ id: cafe.id, kind, name: cafe.name, lat: cafe.lat, lng: cafe.lng, rating_avg: cafe.rating_avg }]} zoom={15} />
        </div>

        {!cafe.claimed && !cafe.owner && !cafe.can_edit && <ClaimPlace cafe={cafe} loggedIn={loggedIn} myClaim={cafe.my_claim} />}
        </section>

        <section className="cafe-reviews">
        <PhotoGrid
          title={t("photos.title")}
          max={5}
          photos={checkins.items
            .filter((c) => c.photo_url)
            .map((c) => ({
              src: c.photo_url!,
              alt: t("place.photoBy", { user: c.user.username ? `@${c.user.username}` : t("common.someone"), place: cafe.name }),
              caption: [c.user.username && `@${c.user.username}`, `★ ${rating(c.rating)}`, c.drink].filter(Boolean).join(" · "),
              href: c.user.username ? `/u/${c.user.username}` : undefined,
              like: { checkinId: c.id, count: c.likes_count, liked: c.liked, viewer },
            }))}
        />
        {focusAnchor && <ScrollTo id={`checkin-${focusAnchor}`} />}
        {openComments && focus != null && !checkins.items.some((c) => c.id === focus) && (
          <CommentsButton bare defaultOpen target={{ checkinId: focus, context: cafe.name }} viewerId={loggedIn ? (viewerId ?? null) : null} />
        )}
        <span className="eyebrow" style={{ marginTop: 4 }}>
          {t("place.reviewsTitle")}
        </span>
        {checkins.items.length === 0 ? (
          <p className="muted" style={{ margin: 0, fontSize: 14 }}>
            {t("place.noReviews")}
          </p>
        ) : (
          checkins.items.map((c) => (
            <div key={c.id} id={`checkin-${c.public_id ?? c.id}`} className="review" data-highlight={c.id === focus || undefined}>
              <Avatar user={c.user} size={36} />
              <div className="review-main">
                <span className="review-line">
                  {c.user.username ? <Link href={`/u/${c.user.username}`}>@{c.user.username}</Link> : <strong>{t("common.someone")}</strong>}{" "}
                  {cafe.owner != null && c.user.id === cafe.owner.id && <span className="owner-badge">{t("owner.badge")}</span>}{" "}
                  <span style={{ color: "var(--star)", fontWeight: 700 }}>★ {rating(c.rating)}</span>
                  {c.drink && <span style={{ color: "var(--muted)" }}> · {c.drink}</span>}
                </span>
                {c.note && <span className="review-note">{c.note}</span>}
                <ReviewActions checkin={c} place={cafe.name} viewerId={loggedIn ? (viewerId ?? null) : null} open={openComments && c.id === focus} />
              </div>
              <LikeButton checkinId={c.id} count={c.likes_count} liked={c.liked} viewer={viewer} />
              <CheckinMenu checkinId={c.id} link={checkinHref({ ...c, cafe })} authorId={c.user.id} viewerId={loggedIn ? viewerId : null} admin={admin} />
            </div>
          ))
        )}
        </section>
      </div>
    </main>
  );
}

// Comentar y repostear en cada reseña (contrato v6). Comentar sale si el autor los habilitó o ya hay comentarios.
function ReviewActions({ checkin: c, place, viewerId, open }: { checkin: Checkin; place: string; viewerId: number | null; open: boolean }) {
  const count = c.comments_count ?? 0;
  const showComments = Boolean(c.comments_enabled) || count > 0 || open;
  const own = viewerId != null && c.user.id === viewerId;
  if (!showComments && own) return null;
  return (
    <span style={{ display: "flex", alignItems: "center", margin: "0 0 -6px -10px" }}>
      {showComments && (
        <CommentsButton
          target={{ checkinId: c.id, enabled: c.comments_enabled !== false, context: c.user.username ? `@${c.user.username} · ${place}` : place }}
          count={count}
          viewerId={viewerId}
          defaultOpen={open}
        />
      )}
      {!own && <RepostButton checkinId={c.id} count={c.reposts_count ?? 0} reposted={c.reposted} loggedIn={viewerId != null} />}
    </span>
  );
}
