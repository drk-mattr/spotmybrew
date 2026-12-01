import type { NextConfig } from "next";

// Todas las pantallas dependen de la sesión del usuario, así que se renderizan por request.
// Sin Cache Components para mantenerlo simple en el MVP.
const nextConfig: NextConfig = {
  poweredByHeader: false,
};

export default nextConfig;
