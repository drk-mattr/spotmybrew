"use client";

// Mapa de la portada con MapLibre GL. Solo se carga en el navegador (next/dynamic con ssr: false en Mapa.tsx).
import "maplibre-gl/dist/maplibre-gl.css";
import maplibregl from "maplibre-gl";
import { useEffect, useRef } from "react";
import type { MapCafe } from "@/lib/types";
import { useT } from "@/i18n/client";
import { DESKTOP, DETAIL_ZOOM, TIJUANA, core, declutter, loadStyle, pinElement } from "@/lib/mapkit";
import { circle, circleBounds, type LatLng } from "@/lib/area";

type Props = {
  cafes: MapCafe[];
  selected: number | null;
  hovered: number | null;
  me: { lat: number; lng: number } | null;
  onSelect: (id: number | null) => void;
  onHover: (id: number | null) => void;
  // Búsqueda por radio: se dibuja el círculo y el mapa encuadra el círculo en vez de los pines.
  area?: { center: LatLng; radius_m: number } | null;
  // Cada vez que el mapa termina de moverse; `byUser` si fue por arrastrar o hacer zoom (no por encuadrar).
  onMoveEnd?: (center: LatLng, byUser: boolean) => void;
  // "inset": el mapa no está tapado por el panel de la portada (p. ej. /explorar).
  inset?: boolean;
  // Centro inicial (tu ubicación aproximada); sin él, Tijuana.
  center?: LatLng | null;
};

const AREA_SOURCE = "area";

// Lo que tapan el panel (escritorio) o el encabezado y la hoja (móvil), para encuadrar en el área visible.
function padding(inset = false) {
  if (inset) return { top: 40, bottom: 40, left: 40, right: 40 };
  if (window.matchMedia(DESKTOP).matches) {
    const panel = Math.min(400, Math.max(320, window.innerWidth * 0.36));
    return { top: 60, bottom: 140, left: panel + 56, right: 70 };
  }
  return { top: 200, bottom: 270, left: 28, right: 28 };
}

// Círculo de la búsqueda por radio: relleno tenue y borde punteado en el color de acento.
function drawArea(m: maplibregl.Map, area: Props["area"]) {
  const data: GeoJSON.FeatureCollection = { type: "FeatureCollection", features: area ? [circle(area.center, area.radius_m)] : [] };
  const source = m.getSource(AREA_SOURCE) as maplibregl.GeoJSONSource | undefined;
  if (source) return source.setData(data);
  m.addSource(AREA_SOURCE, { type: "geojson", data });
  m.addLayer({ id: "area-fill", type: "fill", source: AREA_SOURCE, paint: { "fill-color": "#ff6a2b", "fill-opacity": 0.07 } });
  m.addLayer({ id: "area-line", type: "line", source: AREA_SOURCE, paint: { "line-color": "#ff6a2b", "line-width": 2, "line-opacity": 0.75, "line-dasharray": [2, 1.5] } });
}

export default function MapView({ cafes, selected, hovered, me, onSelect, onHover, area = null, onMoveEnd, inset = false, center = null }: Props) {
  // `tr` (no `t`): los efectos de abajo ya usan `t` para sus timers.
  const tr = useT();
  const box = useRef<HTMLDivElement>(null);
  const map = useRef<maplibregl.Map | null>(null);
  const pins = useRef(new Map<number, { marker: maplibregl.Marker; el: HTMLButtonElement }>());
  const meMarker = useRef<maplibregl.Marker | null>(null);
  const handlers = useRef({ onSelect, onHover, onMoveEnd });
  const areaRef = useRef(area);
  const fitted = useRef("");
  const state = useRef({ cafes, selected, hovered });
  const relayout = useRef<() => void>(() => {});

  useEffect(() => {
    state.current = { cafes, selected, hovered };
  }, [cafes, selected, hovered]);

  // Antes que el efecto de los pines: con círculo, los pines no encuadran.
  useEffect(() => {
    areaRef.current = area;
  }, [area]);

  useEffect(() => {
    handlers.current = { onSelect, onHover, onMoveEnd };
  }, [onSelect, onHover, onMoveEnd]);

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
          center: center ? [center.lng, center.lat] : TIJUANA,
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
        m.on("moveend", (e) => {
          const c = m.getCenter();
          handlers.current.onMoveEnd?.({ lat: c.lat, lng: c.lng }, Boolean((e as { originalEvent?: Event }).originalEvent));
        });
        // Si los tiles fallan antes de pintar la primera vez, se muestra el fondo de respaldo (los pines siguen).
        let tileErrors = 0;
        let painted = false;
        m.once("idle", () => (painted = m.areTilesLoaded()));
        m.on("error", () => {
          if (painted || ++tileErrors < 3 || !box.current) return;
          box.current.setAttribute("data-failed", tr("home.mapFailed"));
          box.current.classList.add("map-failed");
        });
        map.current = m;
        box.current.dispatchEvent(new Event("mapready"));
      })
      .catch(() => {
        box.current?.setAttribute("data-failed", tr("home.mapFailed"));
        box.current?.classList.add("map-failed");
      });
    return () => {
      cancelled = true;
      markers.clear();
      map.current?.remove();
      map.current = null;
    };
    // Solo al montar: el centro inicial no mueve un mapa ya creado.
    // eslint-disable-next-line react-hooks/exhaustive-deps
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
          const el = pinElement(cafe, tr);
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
      if (areaRef.current) fitted.current = key;
      else if (key && key !== fitted.current) {
        const first = !fitted.current;
        fitted.current = key;
        // Con un solo lugar no se encuadra (quedaría en zoom máximo, sin calles): vista de ciudad centrada en él.
        if (cafes.length === 1) m.easeTo({ center: [cafes[0].lng, cafes[0].lat], zoom: 12.5, padding: padding(inset), duration: first ? 0 : 600 });
        else m.fitBounds(core(cafes), { padding: padding(inset), maxZoom: 14, duration: first ? 0 : 600 });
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
  }, [cafes, inset, tr]);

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
      const p = padding(inset);
      const pt = m.project([cafe.lng, cafe.lat]);
      const { clientWidth: w, clientHeight: h } = m.getContainer();
      const inView = pt.x > p.left && pt.x < w - p.right - (!inset && window.matchMedia(DESKTOP).matches ? 380 : 0) && pt.y > p.top && pt.y < h - p.bottom;
      if (!inView || m.getZoom() < DETAIL_ZOOM) {
        m.easeTo({ center: [cafe.lng, cafe.lat], zoom: Math.max(m.getZoom(), 14), padding: p, duration: 500 });
      }
    }
  }, [selected, hovered, cafes, inset]);

  // Tu ubicación (solo si tocaste "Cerca de mí"). Con búsqueda por radio, el encuadre lo pone el círculo.
  useEffect(() => {
    const place = () => {
      const m = map.current;
      if (!m) return;
      if (!me) {
        meMarker.current?.remove();
        meMarker.current = null;
        return;
      }
      if (!meMarker.current) {
        const el = document.createElement("div");
        el.className = "me-dot";
        meMarker.current = new maplibregl.Marker({ element: el }).setLngLat([me.lng, me.lat]).addTo(m);
      } else meMarker.current.setLngLat([me.lng, me.lat]);
      if (!areaRef.current) m.flyTo({ center: [me.lng, me.lat], zoom: 14, padding: padding(inset), duration: 900 });
    };
    const el = box.current;
    if (map.current) place();
    else el?.addEventListener("mapready", place, { once: true });
    return () => el?.removeEventListener("mapready", place);
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [me]);

  // Círculo del radio y encuadre. Al quitarlo, se vuelve a encuadrar los pines.
  const areaKey = area ? `${area.center.lat},${area.center.lng},${area.radius_m}` : "";
  useEffect(() => {
    const draw = () => {
      const m = map.current;
      if (!m) return;
      const apply = () => {
        drawArea(m, area);
        if (area) m.fitBounds(circleBounds(area.center, area.radius_m), { padding: padding(inset), duration: 700 });
        else fitted.current = "";
      };
      if (m.isStyleLoaded()) apply();
      else m.once("load", apply);
    };
    const el = box.current;
    if (map.current) draw();
    else el?.addEventListener("mapready", draw, { once: true });
    return () => el?.removeEventListener("mapready", draw);
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [areaKey]);

  return <div ref={box} className="map-canvas" />;
}
