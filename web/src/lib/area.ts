"use client";

import { clientApi } from "@/lib/client";
import { metersBetween } from "@/lib/format";
import type { AreaResult, MapCafe } from "@/lib/types";

export type LatLng = { lat: number; lng: number };
export type Area = { center: LatLng; radius_m: number; items: MapCafe[] };

// Todos los lugares de nuestra base dentro del círculo (con o sin calificaciones), ordenados por distancia.
// El tipo se filtra en el navegador para que los chips muestren cuántos hay de cada uno.
export async function fetchArea(center: LatLng, radius: number): Promise<Area> {
  const qs = new URLSearchParams({ lat: center.lat.toFixed(5), lng: center.lng.toFixed(5), radius_m: String(radius) });
  const res = await clientApi<AreaResult>(`/cafes/map?${qs}`);
  const items = res.items
    .map((c) => ({ ...c, distance_m: c.distance_m ?? metersBetween(center, c) }))
    .filter((c) => c.distance_m <= radius)
    .sort((a, b) => a.distance_m - b.distance_m);
  return { center, radius_m: radius, items };
}

// Polígono de un círculo en el mapa (GeoJSON), suficiente para radios de hasta decenas de km.
export function circle(center: LatLng, radius: number, steps = 72): GeoJSON.Feature<GeoJSON.Polygon> {
  const lat = (center.lat * Math.PI) / 180;
  const dy = radius / 111_320;
  const dx = radius / (111_320 * Math.cos(lat));
  const ring: [number, number][] = [];
  for (let i = 0; i <= steps; i++) {
    const a = (i / steps) * 2 * Math.PI;
    ring.push([center.lng + dx * Math.cos(a), center.lat + dy * Math.sin(a)]);
  }
  return { type: "Feature", properties: {}, geometry: { type: "Polygon", coordinates: [ring] } };
}

export function circleBounds(center: LatLng, radius: number): [[number, number], [number, number]] {
  const dy = radius / 111_320;
  const dx = radius / (111_320 * Math.cos((center.lat * Math.PI) / 180));
  return [
    [center.lng - dx, center.lat - dy],
    [center.lng + dx, center.lat + dy],
  ];
}
