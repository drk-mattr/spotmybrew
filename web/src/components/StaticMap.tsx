"use client";

// Mapa chico sin interacción (barra lateral del feed, Explorar, ficha del lugar). Solo en el navegador.
import "maplibre-gl/dist/maplibre-gl.css";
import maplibregl from "maplibre-gl";
import { useRouter } from "next/navigation";
import { useEffect, useRef } from "react";
import type { MapCafe } from "@/lib/types";
import { core, declutter, loadStyle, pinElement } from "@/lib/mapkit";
import { useT } from "@/i18n/client";

export type MapPoint = Pick<MapCafe, "id" | "slug" | "kind" | "name" | "lat" | "lng" | "rating_avg">;

export default function StaticMap({ points, zoom = 14.5, href }: { points: MapPoint[]; zoom?: number; href?: (p: MapPoint) => string }) {
  const box = useRef<HTMLDivElement>(null);
  const router = useRouter();
  const t = useT();
  const key = points.map((p) => p.id).join(",");

  useEffect(() => {
    let map: maplibregl.Map | null = null;
    let cancelled = false;
    loadStyle()
      .then((style) => {
        if (cancelled || !box.current || points.length === 0) return;
        map = new maplibregl.Map({
          container: box.current,
          style,
          center: [points[0].lng, points[0].lat],
          zoom,
          interactive: false,
          attributionControl: { compact: true },
        });
        // La atribución compacta arranca abierta; en un mapa sin interacción la dejamos como botón (i).
        map.once("load", () => box.current?.querySelector(".maplibregl-ctrl-attrib")?.classList.remove("maplibregl-compact-show"));
        if (points.length > 1) map.fitBounds(core(points), { padding: 48, maxZoom: 14.5, duration: 0 });
        const pins = new Map<number, { el: HTMLElement }>();
        [...points].reverse().forEach((p, i) => {
          const el = pinElement(p, t);
          el.style.zIndex = String(i + 1);
          if (href) el.addEventListener("click", () => router.push(href(p)));
          else el.tabIndex = -1;
          new maplibregl.Marker({ element: el, anchor: "bottom" }).setLngLat([p.lng, p.lat]).addTo(map!);
          pins.set(p.id, { el });
        });
        declutter(map, points, pins);
      })
      .catch(() => box.current?.classList.add("map-failed"));
    return () => {
      cancelled = true;
      map?.remove();
    };
  }, [key]); // eslint-disable-line react-hooks/exhaustive-deps

  return <div ref={box} className="static-map" />;
}
