// Constantes que no se traducen. Todos los textos de la interfaz viven en src/messages/<idioma>.json
// y se leen con `await getT()` (Server Components) o `useT()` (Client Components); ver src/i18n.
export const BRAND = "SpotMyBrew";
export const TAGLINE = "The Brew Social Network";
export const CONTACT_EMAIL = "hola@spotmybrew.com";

// Mapa con radio: buscar todos los lugares de nuestra base dentro de un círculo.
export const AREA_RADII = [500, 1000, 2000, 5000, 10000];
export const DEFAULT_RADIUS = 2000;
export const radiusLabel = (m: number) => (m < 1000 ? `${m} m` : `${m / 1000} km`);

// Valores que manda el API en los reclamos (las etiquetas salen de owner.roles en el diccionario).
export const OWNER_ROLES = ["dueño", "gerente", "empleado"] as const;
