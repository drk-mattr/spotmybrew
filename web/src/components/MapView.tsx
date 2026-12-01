"use client";

// Mapa de la portada con MapLibre GL. Solo se carga en el navegador (next/dynamic con ssr: false en Mapa.tsx).
import "maplibre-gl/dist/maplibre-gl.css";
import maplibregl from "maplibre-gl";
import { useEffect, useRef } from "react";
import type { MapCafe } from "@/lib/types";
import { HOME } from "@/lib/copy";
import { DESKTOP, DETAIL_ZOOM, TIJUANA, core, declutter, loadStyle, pinElement } from "@/lib/mapkit";

type Props = {
  cafes: MapCafe[];
  selected: number | null;
  hovered: number | null;
  me: { lat: number; lng: number } | null;
  onSelect: (id: number | null) => void;
  onHover: (id: number | null) => void;
};

const MAP_FAILED = HOME.mapFailed;

// Lo que tapan el panel (escritorio) o el encabezado y la hoja (móvil), para encuadrar en el área visible.
function padding() {
  if (window.matchMedia(DESKTOP).matches) {
    const panel = Math.min(400, Math.max(320, window.innerWidth * 0.36));
    return { top: 60, bottom: 140, left: panel + 56, right: 70 };
  }
  return { top: 200, bottom: 270, left: 28, right: 28 };
}

export default function MapView({ cafes, selected, hovered, me, onSelect, onHover }: Props) {
  const box = useRef<HTMLDivElement>(null);
  const map = useRef<maplibregl.Map | null>(null);
  const pins = useRef(new Map<number, { marker: maplibregl.Marker; el: HTMLButtonElement }>());
  const meMarker = useRef<maplibregl.Marker | null>(null);
  const handlers = useRef({ onSelect, onHover });
  const fitted = useRef("");
  const state = useRef({ cafes, selected, hovered });
  const relayout = useRef<() => void>(() => {});

  useEffect(() => {
    state.current = { cafes, selected, hovered };
  }, [cafes, selected, hovered]);

  useEffect(() => {
    handlers.current = { onSelect, onHover };
  }, [onSelect, onHover]);

  // Crear el mapa una vez.
  useEffect(() => {
    let cancelled = false;
    const markers = pins.current;
    loadStyle()
      .then((style) => {
        if (cancelled || !box.current) return;
        const m = new maplibregl.Map({
          container: box.current,
          style,
          center: TIJUANA,
          zoom: 12,
          minZoom: 9,
          maxZoom: 18,
          dragRotate: false,
          pitchWithRotate: false,
          attributionControl: { compact: false },
        });
        m.touchZoomRotate.disableRotation();
        if (window.matchMedia(DESKTOP).matches) m.addControl(new maplibregl.NavigationControl({ showCompass: false }), "bottom-right");
        let frame = 0;
        relayout.current = () => {
          cancelAnimationFrame(frame);
          frame = requestAnimationFrame(() => {
            const { cafes: list, selected: sel, hovered: hov } = state.current;
            declutter(m, list, pins.current, [sel, hov]);
          });
        };
        m.on("move", () => relayout.current());
        m.on("click", () => handlers.current.onSelect(null));
        // Si los tiles fallan antes de pintar la primera vez, se muestra el fondo de respaldo (los pines siguen).
        let tileErrors = 0;
        let painted = false;
        m.once("idle", () => (painted = m.areTilesLoaded()));
        m.on("error", () => {
          if (painted || ++tileErrors < 3 || !box.current) return;
          box.current.setAttribute("data-failed", MAP_FAILED);
          box.current.classList.add("map-failed");
        });
        map.current = m;
        box.current.dispatchEvent(new Event("mapready"));
      })
      .catch(() => {
        box.current?.setAttribute("data-failed", MAP_FAILED);
        box.current?.classList.add("map-failed");
      });
    return () => {
      cancelled = true;
      markers.clear();
      map.current?.remove();
      map.current = null;
    };
  }, []);

  // Pines: agregar, quitar y encuadrar cuando cambia el conjunto visible.
  useEffect(() => {
    const sync = () => {
      const m = map.current;
      if (!m) return;
      const want = new Set(cafes.map((c) => c.id));
      for (const [id, pin] of pins.current) {
        if (!want.has(id)) {
          pin.marker.remove();
          pins.current.delete(id);
        }
      }
      // Los mejores al final del DOM para que queden encima cuando se enciman.
      [...cafes].reverse().forEach((cafe, i) => {
        let pin = pins.current.get(cafe.id);
        if (!pin) {
          const el = pinElement(cafe);
          el.addEventListener("click", (e) => {
            e.stopPropagation();
            handlers.current.onSelect(cafe.id);
          });
          el.addEventListener("mouseenter", () => handlers.current.onHover(cafe.id));
          el.addEventListener("mouseleave", () => handlers.current.onHover(null));
          const marker = new maplibregl.Marker({ element: el, anchor: "bottom" }).setLngLat([cafe.lng, cafe.lat]).addTo(m);
          pin = { marker, el };
          pins.current.set(cafe.id, pin);
        }
        pin.el.style.zIndex = String(i + 1);
      });

      const key = cafes.map((c) => c.id).join(",");
      if (key && key !== fitted.current) {
        const first = !fitted.current;
        fitted.current = key;
        // Con un solo lugar no se encuadra (quedaría en zoom máximo, sin calles): vista de ciudad centrada en él.
        if (cafes.length === 1) m.easeTo({ center: [cafes[0].lng, cafes[0].lat], zoom: 12.5, padding: padding(), duration: first ? 0 : 600 });
        else m.fitBounds(core(cafes), { padding: padding(), maxZoom: 14, duration: first ? 0 : 600 });
      }
      relayout.current();
    };
    const el = box.current;
    if (map.current) sync();
    else el?.addEventListener("mapready", sync, { once: true });
    const t = setTimeout(sync, 250);
    return () => {
      clearTimeout(t);
      el?.removeEventListener("mapready", sync);
    };
  }, [cafes]);

  // Seleccionado y hover: clases en el pin; al seleccionar, centrarlo si quedó fuera de vista.
  useEffect(() => {
    for (const [id, { el }] of pins.current) {
      el.classList.toggle("on", id === selected);
      el.classList.toggle("hover", id === hovered && id !== selected);
    }
    relayout.current();
    const m = map.current;
    const cafe = cafes.find((c) => c.id === selected);
    if (m && cafe) {
      const p = padding();
      const pt = m.project([cafe.lng, cafe.lat]);
      const { clientWidth: w, clientHeight: h } = m.getContainer();
      const inView = pt.x > p.left && pt.x < w - p.right - (window.matchMedia(DESKTOP).matches ? 380 : 0) && pt.y > p.top && pt.y < h - p.bottom;
      if (!inView || m.getZoom() < DETAIL_ZOOM) {
        m.easeTo({ center: [cafe.lng, cafe.lat], zoom: Math.max(m.getZoom(), 14), padding: p, duration: 500 });
      }
    }
  }, [selected, hovered, cafes]);

  // Tu ubicación (solo si tocaste "Cerca de mí").
  useEffect(() => {
    const m = map.current;
    if (!m || !me) return;
    if (!meMarker.current) {
      const el = document.createElement("div");
      el.className = "me-dot";
      meMarker.current = new maplibregl.Marker({ element: el }).setLngLat([me.lng, me.lat]).addTo(m);
    } else meMarker.current.setLngLat([me.lng, me.lat]);
    m.flyTo({ center: [me.lng, me.lat], zoom: 14, padding: padding(), duration: 900 });
  }, [me]);

  return <div ref={box} className="map-canvas" />;
}
