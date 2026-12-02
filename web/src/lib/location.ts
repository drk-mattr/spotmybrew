import "server-only";
import { cookies } from "next/headers";
import { LOC_COOKIE, parseLoc, type Loc } from "@/lib/loc";

// Ubicación aproximada que el navegador guardó (redondeada, ~1 km) para que el servidor pinte lo que hay cerca.
// null si nunca diste permiso: entonces todo se comporta como antes (Tijuana).
export async function getLoc(): Promise<Loc | null> {
  return parseLoc((await cookies()).get(LOC_COOKIE)?.value);
}

// lat/lng para las URLs del API ("" sin ubicación).
export function locQuery(loc: Loc | null, extra: Record<string, string> = {}) {
  return new URLSearchParams({ ...(loc ? { lat: String(loc.lat), lng: String(loc.lng) } : {}), ...extra }).toString();
}
