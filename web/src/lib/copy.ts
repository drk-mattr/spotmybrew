// Textos de la portada pública. Todo en un lugar para poder ajustar el tono sin buscar por componentes.
import { KIND, type Kind } from "@/lib/kinds";

export const BRAND = "SpotMyBrew";
export const TAGLINE = "The Brew Social Network";
export const CITY = "Tijuana";

export const HOME = {
  metaTitle: `${BRAND} · ${TAGLINE}`,
  metaDescription: "El mapa de los mejores cafés y cervecerías de Tijuana, calificados por la gente que los visita.",
  search: "Buscar lugar o bebida",
  searchSite: "Buscar lugar o bebida",
  groupPlaces: "LUGARES",
  groupDrinks: "BEBIDAS",
  seeAll: (q: string) => `Ver todos los resultados de “${q}”`,
  searching: "Buscando…",
  drinkAt: (n: number) => (n === 1 ? "1 calificación aquí" : `${n} calificaciones aquí`),
  drinkUnrated: "Sin calificar todavía",
  noDrink: (q: string) => `Nadie ha calificado un “${q}” todavía.`,
  noDrinkCta: "¿Lo encontraste? Califícalo",
  filters: { all: "Todo", coffee: KIND.coffee.label, beer: KIND.beer.label } as Record<"all" | Kind, string>,
  near: "Cerca de mí",
  nearBusy: "Ubicando…",
  enter: "Entrar",
  myFeed: "Mi feed",
  rankingTitle: "LO MEJOR DE TJ",
  nearTitle: "CERCA DE TI",
  resultsTitle: "RESULTADOS",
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

// Menú de bebidas en la ficha del lugar.
export const MENU = {
  title: "BEBIDAS",
  empty: "Todavía no hay bebidas en el menú. ¿Qué tomaste aquí?",
  add: "Agregar bebida al menú",
  addPlaceholder: "Nombre de la bebida",
  addButton: "Agregar",
  rate: "Calificar",
  unrated: "Sin calificar",
};

// Notificaciones (campana del header y /notificaciones).
export const NOTIF = {
  title: "Notificaciones",
  bell: (n: number) => (n === 0 ? "Notificaciones" : n === 1 ? "Notificaciones, 1 sin leer" : `Notificaciones, ${n} sin leer`),
  followed: "te empezó a seguir",
  followBack: "Seguir también",
  followBackHint: "síguele para ser amigos",
  following: "Siguiendo",
  markAll: "Marcar todo como leído",
  seeAll: "Ver todas",
  more: "Ver más",
  empty: "Aquí verás cuando alguien te siga.",
  loading: "Cargando…",
  failed: "No se pudieron cargar. Intenta de nuevo.",
  retry: "Reintentar",
};

// Feed de Amigos: solo follows mutuos.
export const FRIENDS = {
  empty: "Aquí salen tus amigos: personas que sigues y te siguen.",
  emptyHint: "Sigue a gente del feed de la ciudad; cuando te sigan de vuelta, sus calificaciones salen aquí.",
  emptyCta: "Ver lo que pasa en Tijuana",
};
