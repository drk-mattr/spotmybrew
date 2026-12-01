"use client";

import { useEffect, useState } from "react";
import { distance, metersBetween } from "@/lib/format";

// Distancia a una cafetería. Usa distance_m si el API ya la mandó; si no, la calcula
// solo si el navegador ya dio permiso de ubicación (nunca pide permiso desde aquí).
export default function Distance({
  to,
  known,
  prefix = "",
  suffix = "",
}: {
  to: { lat: number; lng: number };
  known?: number | null;
  prefix?: string;
  suffix?: string;
}) {
  const [meters, setMeters] = useState<number | null>(null);

  useEffect(() => {
    if (known != null || typeof navigator === "undefined" || !navigator.permissions || !navigator.geolocation) return;
    let alive = true;
    navigator.permissions
      .query({ name: "geolocation" })
      .then((status) => {
        if (status.state !== "granted") return;
        navigator.geolocation.getCurrentPosition(
          (p) => alive && setMeters(metersBetween({ lat: p.coords.latitude, lng: p.coords.longitude }, to)),
          () => {},
          { maximumAge: 300000, timeout: 10000 },
        );
      })
      .catch(() => {});
    return () => {
      alive = false;
    };
  }, [known, to.lat, to.lng]); // eslint-disable-line react-hooks/exhaustive-deps

  const m = known ?? meters;
  return m == null ? null : <>{`${prefix}${distance(m)}${suffix}`}</>;
}
