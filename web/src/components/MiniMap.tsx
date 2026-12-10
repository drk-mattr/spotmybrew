"use client";

import dynamic from "next/dynamic";
import type { MapPoint } from "./StaticMap";
import { cafeHref } from "@/lib/links";

// maplibre-gl fuera del bundle del servidor: el mapa chico se carga solo en el navegador.
const StaticMap = dynamic(() => import("./StaticMap"), { ssr: false, loading: () => <div className="static-map" /> });

export default function MiniMap({ points, zoom, linkToPlace = false }: { points: MapPoint[]; zoom?: number; linkToPlace?: boolean }) {
  return <StaticMap points={points} zoom={zoom} href={linkToPlace ? (p) => cafeHref(p) : undefined} />;
}
