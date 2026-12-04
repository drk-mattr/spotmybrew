// Piezas compartidas de los mapas (portada y mapas chicos). Solo se importa desde componentes de cliente.
import type { LngLatBoundsLike, StyleSpecification } from "maplibre-gl";
import type { T } from "@/i18n/translate";
import type { MapCafe } from "@/lib/types";
import { KIND } from "@/lib/kinds";
import { rating } from "@/lib/format";

// CARTO Dark Matter: gratis y sin API key. La atribución (OSM + CARTO) viene en el estilo y se muestra abajo.
export const STYLE_URL = "https://basemaps.cartocdn.com/gl/dark-matter-gl-style/style.json";
export const TIJUANA: [number, number] = [-117.0382, 32.5149];
export const DESKTOP = "(min-width: 640px)";
export const DETAIL_ZOOM = 12.6;
// Mismos trazos que components/KindIcon.tsx, como texto para los pines (elementos DOM fuera de React).
export const GLYPH = {
  coffee: '<path d="M4 9h12v6a5 5 0 0 1-5 5H9a5 5 0 0 1-5-5z"/><path d="M16 11h1.5a2.5 2.5 0 0 1 0 5H16"/><path d="M8 3c-.6.8-.6 1.7 0 2.5M12 3c-.6.8-.6 1.7 0 2.5"/>',
  beer: '<path d="M6 8h9v11a2 2 0 0 1-2 2H8a2 2 0 0 1-2-2z"/><path d="M15 11h2a2 2 0 0 1 2 2v2a2 2 0 0 1-2 2h-2"/><path d="M6 8a2.5 2.5 0 0 1 1.5-4.5A3 3 0 0 1 12 3a2.8 2.8 0 0 1 3 3v2"/>',
};

// Lleva el gris neutro de Dark Matter a los cafés tostados de Night Roast.
export function roast(style: StyleSpecification): StyleSpecification {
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

export function pinElement(cafe: Pick<MapCafe, "kind" | "name" | "rating_avg">, t: T) {
  const el = document.createElement("button");
  el.type = "button";
  el.className = "pin";
  el.dataset.kind = cafe.kind;
  el.style.setProperty("--k", KIND[cafe.kind].color);
  const unrated = cafe.rating_avg == null;
  if (unrated) el.dataset.unrated = "";
  el.setAttribute("aria-label", unrated ? t("map.pinUnrated", { name: cafe.name }) : t("map.pinRated", { name: cafe.name, rating: rating(cafe.rating_avg) }));
  const dot = document.createElement("span");
  dot.className = "pin-dot";
  dot.innerHTML = `<svg width="13" height="13" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.6" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">${GLYPH[cafe.kind]}</svg>`;
  const num = document.createElement("span");
  num.className = "pin-num";
  num.textContent = unrated ? "" : rating(cafe.rating_avg);
  el.append(dot);
  if (!unrated) el.append(num);
  return el;
}

// Encuadre: con muchos lugares, ignora los extremos (p10–p90) para que el centro de la ciudad se vea de cerca.
export function core(cafes: Pick<MapCafe, "lat" | "lng">[]): LngLatBoundsLike {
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

let styleOnce: Promise<StyleSpecification> | null = null;
// El estilo se descarga y se tuesta una sola vez por página.
export function loadStyle() {
  styleOnce ??= fetch(STYLE_URL)
    .then((r) => r.json() as Promise<StyleSpecification>)
    .then(roast)
    .catch((e) => {
      styleOnce = null;
      throw e;
    });
  return styleOnce;
}

type MapLike = { project: (lngLat: [number, number]) => { x: number; y: number } };

// Como Google Maps: en orden de ranking, cada pin se muestra completo si no choca con uno ya puesto;
// si choca, queda como punto. El seleccionado y el del hover siempre van completos.
export function declutter(m: MapLike, cafes: Pick<MapCafe, "id" | "lat" | "lng">[], pins: Map<number, { el: HTMLElement }>, keep: (number | null)[] = []) {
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

