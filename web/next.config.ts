import type { NextConfig } from "next";
import { PHASE_DEVELOPMENT_SERVER } from "next/constants";

// Todas las pantallas dependen de la sesión del usuario, así que se renderizan por request.
// Sin Cache Components para mantenerlo simple en el MVP.
export default function config(phase: string): NextConfig {
  return {
    poweredByHeader: false,
    // Los archivos *.dev.tsx (src/app/dev: pantallas con datos de ejemplo) solo existen con `next dev`.
    // En `next build` no se reconocen como páginas y quedan fuera del build de producción.
    ...(phase === PHASE_DEVELOPMENT_SERVER ? { pageExtensions: ["dev.tsx", "tsx", "ts", "jsx", "js"] } : {}),
  };
}
