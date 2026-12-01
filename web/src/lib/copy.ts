// Textos de la portada pública. Todo en un lugar para poder ajustar el tono sin buscar por componentes.
import { KIND, type Kind } from "@/lib/kinds";

export const BRAND = "SpotMyBrew";
export const TAGLINE = "The Brew Social Network";
export const CITY = "Tijuana";

export const HOME = {
  metaTitle: `${BRAND} · ${TAGLINE}`,
  metaDescription: "El mapa de los mejores cafés y cervecerías de Tijuana, calificados por la gente que los visita.",
  search: "Buscar un lugar",
  searchSite: "Buscar café o cerveza",
  filters: { all: "Todo", coffee: KIND.coffee.label, beer: KIND.beer.label } as Record<"all" | Kind, string>,
  near: "Cerca de mí",
  nearBusy: "Ubicando…",
  enter: "Entrar",
  myFeed: "Mi feed",
  rankingTitle: "LO MEJOR DE TJ",
  nearTitle: "CERCA DE TI",
  places: (n: number) => (n === 1 ? "1 lugar" : `${n} lugares`),
  nowTitle: `AHORA EN ${CITY.toUpperCase()}`,
  rankIn: (rank: number) => `#${rank} EN ${CITY.toUpperCase()}`,
  see: "Ver lugar",
  rateHere: "Calificar aquí",
  close: "Cerrar",
  noResults: (q: string) => `Nada con “${q}” todavía.`,
  empty: "Todavía no hay lugares calificados. ¡Sé el primero!",
  rankingNote: "El ranking pesa cuántas calificaciones tiene cada lugar: una sola de 5 no le gana a muchas de 4.6.",
  cta: "Califica lo que tomas y descubre lo mejor de la ciudad.",
  // Portada con pocos lugares todavía (estado inicial de la ciudad).
  introTag: TAGLINE.toUpperCase(),
  introTitle: "Lo que se toma en Tijuana, calificado por su gente.",
  introText: "Califica cafés y cervezas, sigue a tus amigos y arma con ellos el mapa de los mejores lugares de la ciudad.",
  introFirst: "Sé el primero en calificar tu lugar favorito.",
  introCta: "Calificar un lugar",
  introJoin: "Crear cuenta gratis",
  mapFailed: "El mapa no cargó. La lista sigue aquí.",
  ctaButton: "Crear cuenta",
};
