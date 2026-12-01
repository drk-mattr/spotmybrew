"use client";

// Mapa de la portada con MapLibre GL. Solo se carga en el navegador (next/dynamic con ssr: false en Mapa.tsx).
import "maplibre-gl/dist/maplibre-gl.css";
import maplibregl, { type LngLatBoundsLike, type StyleSpecification } from "maplibre-gl";
import { useEffect, useRef } from "react";
import type { MapCafe } from "@/lib/types";
import { KIND } from "@/lib/kinds";
import { rating } from "@/lib/format";

// CARTO Dark Matter: gratis y sin API key. La atribución (OSM + CARTO) viene en el estilo y se muestra abajo.
const STYLE_URL = "https://basemaps.cartocdn.com/gl/dark-matter-gl-style/style.json";
const TIJUANA: [number, number] = [-117.03, 32.515];
const DESKTOP = "(min-width: 900px)";
const DETAIL_ZOOM = 12.6;
// Mismos trazos que components/KindIcon.tsx, como texto para los pines (elementos DOM fuera de React).
const GLYPH = {
  coffee: '<path d="M4 9h12v6a5 5 0 0 1-5 5H9a5 5 0 0 1-5-5z"/><path d="M16 11h1.5a2.5 2.5 0 0 1 0 5H16"/><path d="M8 3c-.6.8-.6 1.7 0 2.5M12 3c-.6.8-.6 1.7 0 2.5"/>',
  beer: '<path d="M6 8h9v11a2 2 0 0 1-2 2H8a2 2 0 0 1-2-2z"/><path d="M15 11h2a2 2 0 0 1 2 2v2a2 2 0 0 1-2 2h-2"/><path d="M6 8a2.5 2.5 0 0 1 1.5-4.5A3 3 0 0 1 12 3a2.8 2.8 0 0 1 3 3v2"/>',
};

type Props = {
  cafes: MapCafe[];
  selected: number | null;
  hovered: number | null;
  me: { lat: number; lng: number } | null;
  onSelect: (id: number | null) => void;
  onHover: (id: number | null) => void;
};

// Lleva el gris neutro de Dark Matter a los cafés tostados de Night Roast.
function roast(style: StyleSpecification): StyleSpecification {
  const ground = "#16110d";
  const layers = style.layers.map((layer) => {
    const id = layer.id;
    const paint = { ...(layer as { paint?: Record<string, unknown> }).paint };
    if (layer.type === "background") paint["background-color"] = ground;
    else if (layer.type === "fill") {
      if (id === "water") paint["fill-color"] = "#0c1012";
      else if (id.startsWith("building")) {
        paint["fill-color"] = "#211a15";
        paint["fill-outline-color"] = ground;
      } else if (id !== "landuse_residential" && id !== "water_shadow") paint["fill-color"] = ground;
    } else if (layer.type === "line") {
      if (id.startsWith("boundary_country")) paint["line-color"] = "#5a4a3d";
      else if (id.startsWith("boundary")) paint["line-color"] = "#2a221c";
      else if (id === "waterway") paint["line-color"] = "#1b2328";
      else if (/_(mot|trunk)_fill|road_pri_fill_noramp/.test(id)) paint["line-color"] = "#4a3c31";
      else if (/fill/.test(id) && /(sec|minor|pri)/.test(id)) paint["line-color"] = "#30261f";
      else if (/case/.test(id)) paint["line-color"] = "#1e1813";
      else paint["line-color"] = "#241c17";
    } else if (layer.type === "symbol") {
      if ("text-color" in paint) paint["text-color"] = id.startsWith("road") ? "#7a6a5d" : id.startsWith("place") ? "#a8978a" : "#6b5d52";
      if ("text-halo-color" in paint) paint["text-halo-color"] = "#120e0b";
      if ("icon-color" in paint) paint["icon-color"] = "#5a4a3d";
    }
    return { ...layer, paint } as typeof layer;
  });
  return { ...style, layers };
}

function pinElement(cafe: MapCafe) {
  const el = document.createElement("button");
  el.type = "button";
  el.className = "pin";
  el.dataset.kind = cafe.kind;
  el.style.setProperty("--k", KIND[cafe.kind].color);
  el.setAttribute("aria-label", `${cafe.name}, ${rating(cafe.rating_avg)} estrellas`);
  const dot = document.createElement("span");
  dot.className = "pin-dot";
  dot.innerHTML = `<svg width="13" height="13" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.6" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">${GLYPH[cafe.kind]}</svg>`;
  const num = document.createElement("span");
  num.className = "pin-num";
  num.textContent = rating(cafe.rating_avg);
  el.append(dot, num);
  return el;
}

// Encuadre: con muchos lugares, ignora los extremos (p10–p90) para que el centro de la ciudad se vea de cerca.
function core(cafes: MapCafe[]): LngLatBoundsLike {
  const range = (values: number[]) => {
    const v = [...values].sort((a, b) => a - b);
    if (v.length < 8) return [v[0], v[v.length - 1]];
    return [v[Math.floor(v.length * 0.1)], v[Math.ceil(v.length * 0.9) - 1]];
  };
  const [w, e] = range(cafes.map((c) => c.lng));
  const [south, north] = range(cafes.map((c) => c.lat));
  return [
    [w, south],
    [e, north],
  ];
}

function padding() {
  if (window.matchMedia(DESKTOP).matches) return { top: 80, bottom: 150, left: 456, right: 80 };
  return { top: 200, bottom: 270, left: 28, right: 28 };
}

// Como Google Maps: en orden de ranking, cada pin se muestra completo si no choca con uno ya puesto;
// si choca, queda como punto. El seleccionado y el del hover siempre van completos.
function declutter(m: maplibregl.Map, cafes: MapCafe[], pins: Map<number, { el: HTMLButtonElement }>, keep: (number | null)[]) {
  const placed: { x: number; y: number }[] = [];
  const order = [...cafes].sort((a, b) => Number(keep.includes(b.id)) - Number(keep.includes(a.id)));
  for (const cafe of order) {
    const pin = pins.get(cafe.id);
    if (!pin) continue;
    const { x, y } = m.project([cafe.lng, cafe.lat]);
    const hit = placed.some((p) => Math.abs(p.x - x) < 64 && Math.abs(p.y - y) < 34);
    const forced = keep.includes(cafe.id);
    if (hit && !forced) pin.el.dataset.dot = "";
    else {
      delete pin.el.dataset.dot;
      placed.push({ x, y });
    }
  }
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
    fetch(STYLE_URL)
      .then((r) => r.json())
      .then((style: StyleSpecification) => {
        if (cancelled || !box.current) return;
        const m = new maplibregl.Map({
          container: box.current,
          style: roast(style),
          center: TIJUANA,
          zoom: 11.8,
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
        map.current = m;
        box.current.dispatchEvent(new Event("mapready"));
      })
      .catch(() => box.current?.classList.add("map-failed"));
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
        if (cafes.length === 1) m.easeTo({ center: [cafes[0].lng, cafes[0].lat], zoom: 14.5, padding: padding(), duration: 600 });
        else {
          const bounds = core(cafes);
          m.fitBounds(bounds, { padding: padding(), maxZoom: 14.5, duration: first ? 0 : 600 });
        }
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
