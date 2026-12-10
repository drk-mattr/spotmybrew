"use client";

import dynamic from "next/dynamic";
import Link from "next/link";
import { useCallback, useEffect, useRef, useState, useSyncExternalStore } from "react";
import { getPosition } from "@/lib/client";
import { DEFAULT_RADIUS, radiusLabel } from "@/lib/copy";
import { useT } from "@/i18n/client";
import { fetchArea, type Area, type LatLng } from "@/lib/area";
import { calificaciones, distance, metersBetween, rating } from "@/lib/format";
import { KIND, type Kind } from "@/lib/kinds";
import { cafeHref, loginHref } from "@/lib/links";
import { TIJUANA } from "@/lib/mapkit";
import RadiusChips from "@/components/RadiusChips";
import FavButton from "@/components/FavButton";
import KindIcon from "@/components/KindIcon";
import { Search } from "@/components/Icons";

const MapView = dynamic(() => import("@/components/MapView"), { ssr: false, loading: () => <div className="map-canvas" /> });
const TJ = { lat: TIJUANA[1], lng: TIJUANA[0] };
const WIDE = "(min-width: 1024px)";

function useWide() {
  return useSyncExternalStore(
    (cb) => {
      const mq = window.matchMedia(WIDE);
      mq.addEventListener("change", cb);
      return () => mq.removeEventListener("change", cb);
    },
    () => window.matchMedia(WIDE).matches,
    () => true,
  );
}

// "Cerca de ti" en /explorar: todos los lugares de nuestra base dentro del radio (con o sin calificaciones),
// ordenados por distancia, con el mapa interactivo y el círculo. Sin permiso de ubicación, desde el centro de Tijuana.
export default function Cerca({ kind, loggedIn, children }: { kind: Kind; loggedIn: boolean; children: React.ReactNode }) {
  const t = useT();
  const wide = useWide();
  const [me, setMe] = useState<LatLng | null>(null);
  const [radius, setRadius] = useState(DEFAULT_RADIUS);
  const [area, setArea] = useState<Area | null>(null);
  const [busy, setBusy] = useState(true);
  const [note, setNote] = useState<string | null>(null);
  const [moved, setMoved] = useState<LatLng | null>(null);
  const [selected, setSelected] = useState<number | null>(null);
  const [hovered, setHovered] = useState<number | null>(null);
  const list = useRef<HTMLDivElement>(null);

  const search = useCallback(
    async (at: LatLng, r: number) => {
      setBusy(true);
      try {
        const next = await fetchArea(at, r);
        setArea({ ...next, items: next.items.filter((c) => c.kind === kind) });
        setMoved(null);
        setNote((n) => (n === t("area.failed") ? null : n));
      } catch {
        setNote(t("area.failed"));
      } finally {
        setBusy(false);
      }
    },
    [kind, t],
  );

  useEffect(() => {
    let alive = true;
    getPosition(t)
      .then((p) => {
        if (!alive) return;
        setMe(p);
        return search(p, DEFAULT_RADIUS);
      })
      .catch(() => {
        if (!alive) return;
        setNote(t("area.noLocation"));
        return search(TJ, DEFAULT_RADIUS);
      });
    return () => {
      alive = false;
    };
  }, [search, t]);

  useEffect(() => {
    if (selected == null) return;
    list.current?.querySelector<HTMLElement>(`[data-id="${selected}"]`)?.scrollIntoView({ block: "nearest", behavior: "smooth" });
  }, [selected]);

  const onMoveEnd = useCallback((c: LatLng, byUser: boolean) => byUser && setMoved(c), []);
  const showZone = moved != null && area != null && metersBetween(moved, area.center) > area.radius_m * 0.25;
  const items = area?.items ?? [];
  const nearMe = area != null && me != null && metersBetween(me, area.center) < 30;

  const map = (
    <div className="explore-map">
      <MapView cafes={items} selected={selected} hovered={hovered} me={me} onSelect={setSelected} onHover={setHovered} area={area} onMoveEnd={onMoveEnd} inset />
      {showZone && (
        <button type="button" className="zone-btn explore-zone" onClick={() => search(moved, radius)} disabled={busy}>
          <Search size={16} color="currentColor" width={2.4} />
          {busy ? t("home.searching") : t("area.searchHere")}
        </button>
      )}
    </div>
  );

  return (
    <>
      <main className="col-main">
        {children}
        <div className="list" ref={list}>
          <div className="explore-radius">
            <RadiusChips
              value={radius}
              active={area != null}
              busy={busy}
              onPick={(r) => {
                setRadius(r);
                search(area?.center ?? me ?? TJ, r);
              }}
            />
          </div>
          {!wide && map}
          <div className="list-head" style={{ padding: "4px 4px 0" }}>
            <span className="eyebrow">{nearMe ? t("area.nearTitle") : t("area.title")}</span>
            {area && <span className="list-count area-count">{t("area.count", { count: items.length, radius: radiusLabel(area.radius_m) })}</span>}
          </div>
          {note && <p className="muted" style={{ margin: "0 4px", fontSize: 13.5 }}>{note}</p>}
          {!area && busy ? (
            <p className="muted">{t("explore.searchingNear")}</p>
          ) : items.length === 0 ? (
            <p className="empty">{t("area.empty", { radius: radiusLabel(area?.radius_m ?? radius) })}</p>
          ) : (
            items.map((c) => {
              const unrated = c.rating_avg == null;
              return (
                <div
                  key={c.id}
                  data-id={c.id}
                  className="row area-row"
                  data-on={c.id === selected || c.id === hovered || undefined}
                  style={{ ["--k" as string]: KIND[c.kind].color }}
                  onMouseEnter={() => setHovered(c.id)}
                  onMouseLeave={() => setHovered(null)}
                >
                  <Link href={cafeHref(c)} className="area-row-main">
                    <span className="hist-tile">
                      {/* eslint-disable-next-line @next/next/no-img-element */}
                      {c.photo_url ? <img src={c.photo_url} alt="" loading="lazy" /> : <KindIcon kind={c.kind} size={22} width={2} />}
                    </span>
                    <span className="row-main">
                      <span className="row-name">{c.name}</span>
                      <span className="row-sub">{[distance(c.distance_m), unrated ? t("menu.unrated") : calificaciones(c.checkins_count, t)].filter(Boolean).join(" · ")}</span>
                    </span>
                    {unrated ? <span className="area-unrated">{t("area.unrated")}</span> : <span className="row-rate">{rating(c.rating_avg)}</span>}
                  </Link>
                  {loggedIn && <FavButton type="cafe" id={c.id} favorited={c.favorited} loggedIn />}
                </div>
              );
            })
          )}
          <p className="area-add">
            {t("area.notHere")}{" "}
            <Link href={loggedIn ? "/calificar" : loginHref("/calificar")}>{t("area.addIt")}</Link>
          </p>
        </div>
      </main>
      {wide && <aside className="col-side explore-side">{map}</aside>}
    </>
  );
}
