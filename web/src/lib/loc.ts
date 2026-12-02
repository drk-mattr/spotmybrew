// Ubicación aproximada del usuario compartida entre navegador y servidor (cookie no httpOnly).
// Se redondea a 2 decimales (~1 km): suficiente para "cerca de ti" sin guardar tu ubicación exacta.
export type Loc = { lat: number; lng: number };
export const LOC_COOKIE = "smb_loc";
export const DEFAULT_AREA = "Tijuana";

export function parseLoc(value: string | undefined | null): Loc | null {
  const m = value?.match(/^(-?\d{1,2}(?:\.\d+)?),(-?\d{1,3}(?:\.\d+)?)$/);
  if (!m) return null;
  const lat = Number(m[1]);
  const lng = Number(m[2]);
  return Math.abs(lat) <= 90 && Math.abs(lng) <= 180 ? { lat, lng } : null;
}

export const roundLoc = (p: Loc): Loc => ({ lat: Math.round(p.lat * 100) / 100, lng: Math.round(p.lng * 100) / 100 });
