"use client";

// Mapa chico con un pin arrastrable para dar de alta un lugar. El pin no se aleja más de RADIUS_M de tu ubicación.
import "maplibre-gl/dist/maplibre-gl.css";
import maplibregl from "maplibre-gl";
import { useEffect, useRef } from "react";
import { loadStyle } from "@/lib/mapkit";
import { ADD_RADIUS_M as RADIUS_M } from "@/lib/kinds";
type Pos = { lat: number; lng: number };

// Recorta un punto a RADIUS_M del centro (aproximación plana; sobra para 150 m).
function clamp(center: Pos, p: Pos): Pos {
  const kx = 111_320 * Math.cos((center.lat * Math.PI) / 180);
  const ky = 110_540;
  const dx = (p.lng - center.lng) * kx;
  const dy = (p.lat - center.lat) * ky;
  const d = Math.hypot(dx, dy);
  if (d <= RADIUS_M) return p;
  const f = RADIUS_M / d;
  return { lat: center.lat + (dy * f) / ky, lng: center.lng + (dx * f) / kx };
}

function circle(center: Pos, meters: number) {
  const kx = 111_320 * Math.cos((center.lat * Math.PI) / 180);
  const coords = Array.from({ length: 65 }, (_, i) => {
    const a = (i / 64) * 2 * Math.PI;
    return [center.lng + (Math.cos(a) * meters) / kx, center.lat + (Math.sin(a) * meters) / 110_540];
  });
  return { type: "Feature" as const, properties: {}, geometry: { type: "Polygon" as const, coordinates: [coords] } };
}

export default function PlacePicker({ me, color, onChange }: { me: Pos; color: string; onChange: (p: Pos) => void }) {
  const box = useRef<HTMLDivElement>(null);
  const pin = useRef<HTMLDivElement | null>(null);

  useEffect(() => {
    let map: maplibregl.Map | null = null;
    let cancelled = false;
    loadStyle()
      .then((style) => {
        if (cancelled || !box.current) return;
        map = new maplibregl.Map({ container: box.current, style, center: [me.lng, me.lat], zoom: 16.2, attributionControl: { compact: true }, dragRotate: false });
        map.touchZoomRotate.disableRotation();
        map.on("load", () => {
          map!.addSource("radius", { type: "geojson", data: circle(me, RADIUS_M) });
          map!.addLayer({ id: "radius-fill", type: "fill", source: "radius", paint: { "fill-color": "#ff6a2b", "fill-opacity": 0.08 } });
          map!.addLayer({ id: "radius-line", type: "line", source: "radius", paint: { "line-color": "#ff6a2b", "line-opacity": 0.5, "line-width": 1.5, "line-dasharray": [2, 2] } });
        });
        const dot = document.createElement("div");
        dot.className = "me-dot";
        new maplibregl.Marker({ element: dot }).setLngLat([me.lng, me.lat]).addTo(map);
        const el = document.createElement("div");
        el.className = "drop-pin";
        el.style.setProperty("--k", color);
        pin.current = el;
        const marker = new maplibregl.Marker({ element: el, anchor: "bottom", draggable: true }).setLngLat([me.lng, me.lat]).addTo(map);
        marker.on("drag", () => {
          const ll = marker.getLngLat();
          const p = clamp(me, { lat: ll.lat, lng: ll.lng });
          if (p.lat !== ll.lat || p.lng !== ll.lng) marker.setLngLat([p.lng, p.lat]);
        });
        marker.on("dragend", () => {
          const ll = marker.getLngLat();
          onChange({ lat: ll.lat, lng: ll.lng });
        });
      })
      .catch(() => box.current?.classList.add("map-failed"));
    return () => {
      cancelled = true;
      map?.remove();
    };
  }, [me.lat, me.lng]); // eslint-disable-line react-hooks/exhaustive-deps

  useEffect(() => {
    pin.current?.style.setProperty("--k", color);
  }, [color]);

  return <div ref={box} className="static-map picker-map" />;
}
