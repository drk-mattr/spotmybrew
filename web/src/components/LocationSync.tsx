"use client";

import { useRouter } from "next/navigation";
import { useEffect } from "react";
import { knownPosition, movedFrom, readLoc } from "@/lib/client";

// Si ya diste permiso de ubicación (nunca lo pide), actualiza la cookie y vuelve a pintar la página si te moviste.
export default function LocationSync() {
  const router = useRouter();
  useEffect(() => {
    let alive = true;
    const before = readLoc();
    // knownPosition guarda la cookie nueva; si cambió de zona, el servidor vuelve a pintar con ella.
    knownPosition().then((p) => {
      if (alive && p && movedFrom(before, p)) router.refresh();
    });
    return () => {
      alive = false;
    };
  }, [router]);
  return null;
}
