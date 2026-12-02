// Textos de la portada pública. Todo en un lugar para poder ajustar el tono sin buscar por componentes.
import { KIND, type Kind } from "@/lib/kinds";

export const BRAND = "SpotMyBrew";
export const TAGLINE = "The Brew Social Network";

export const HOME = {
  metaTitle: `${BRAND} · ${TAGLINE}`,
  metaDescription: "The Brew Social Network — café y cerveza artesanal cerca de ti, calificados por la gente que los visita.",
  search: "Buscar lugar o bebida",
  searchSite: "Buscar lugares, bebidas o personas",
  groupPlaces: "LUGARES",
  groupDrinks: "BEBIDAS",
  groupPeople: "PERSONAS",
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
  // area: ciudad o zona que manda el API (area_name). Sin ella, "cerca de ti".
  rankingTitle: (area?: string | null) => (area ? `LO MEJOR DE ${area.toUpperCase()}` : "LO MEJOR CERCA DE TI"),
  nearTitle: "CERCA DE TI",
  resultsTitle: "RESULTADOS",
  places: (n: number) => (n === 1 ? "1 lugar" : `${n} lugares`),
  nowTitle: (area?: string | null) => (area ? `AHORA EN ${area.toUpperCase()}` : "AHORA CERCA DE TI"),
  rankIn: (rank: number, city?: string | null) => (city ? `#${rank} EN ${city.toUpperCase()}` : `#${rank}`),
  noLocation: "Activa tu ubicación para ver lo que hay cerca de ti",
  useLocation: "Usar mi ubicación",
  see: "Ver lugar",
  rateHere: "Calificar aquí",
  close: "Cerrar",
  noResults: (q: string) => `Nada con “${q}” todavía.`,
  empty: "Todavía no hay lugares calificados. ¡Sé el primero!",
  rankingNote: "El ranking pesa cuántas calificaciones tiene cada lugar: una sola de 5 no le gana a muchas de 4.6.",
  cta: "Califica lo que tomas y descubre lo mejor de la ciudad.",
  // Portada con pocos lugares todavía (estado inicial de la ciudad).
  introTag: TAGLINE.toUpperCase(),
  introTitle: "Lo que se toma cerca de ti, calificado por su gente.",
  introText: "Califica cafés y cervezas, sigue a tus amigos y arma con ellos el mapa de los mejores lugares de tu ciudad.",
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
  liked: (drink: string | null, place: string) => (drink ? `le dio like a tu calificación de ${drink} en ${place}` : `le dio like a tu calificación en ${place}`),
  followBack: "Seguir también",
  followBackHint: "síguele para ser amigos",
  following: "Siguiendo",
  markAll: "Marcar todo como leído",
  seeAll: "Ver todas",
  more: "Ver más",
  empty: "Aquí verás cuando alguien te siga o le dé like a tus calificaciones.",
  loading: "Cargando…",
  failed: "No se pudieron cargar. Intenta de nuevo.",
  retry: "Reintentar",
};

// Mapa con radio: buscar todos los lugares de nuestra base dentro de un círculo.
export const AREA = {
  radii: [500, 1000, 2000, 5000, 10000],
  defaultRadius: 2000,
  label: (m: number) => (m < 1000 ? `${m} m` : `${m / 1000} km`),
  radiusLegend: "Radio de búsqueda",
  searchHere: "Buscar en esta zona",
  searching: "Buscando…",
  count: (n: number, m: number) => `${n === 1 ? "1 lugar" : `${n} lugares`} en ${AREA.label(m)}`,
  title: "EN ESTA ZONA",
  nearTitle: "CERCA DE TI",
  unrated: "Sin calificar",
  clear: "Ver ranking",
  empty: (m: number) => `No hay lugares en ${AREA.label(m)}. Prueba con un radio más grande.`,
  failed: "No se pudo buscar en esta zona. Intenta de nuevo.",
  noLocation: "Activa tu ubicación para ver lo que hay cerca de ti. Mientras, buscamos desde Tijuana.",
  notHere: "¿No está tu lugar?",
  addIt: "Califícalo",
};

// Personas: búsqueda, seguidores y siguiendo.
export const PEOPLE = {
  search: "Buscar personas",
  tabPlaces: "Lugares y bebidas",
  tabPeople: "Personas",
  followers: "Seguidores",
  following: "Siguiendo",
  searchIn: (list: "seguidores" | "siguiendo") => (list === "seguidores" ? "Buscar en seguidores…" : "Buscar en siguiendo…"),
  followsYou: "Te sigue",
  follow: "Seguir",
  followingBtn: "Siguiendo",
  followBack: "Seguir también",
  unfollow: "Dejar de seguir",
  removeFollower: "Quitar seguidor",
  removeTitle: (u: string) => `¿Quitar a @${u} de tus seguidores?`,
  removeLead: "No le avisamos. Puede volver a seguirte si quiere.",
  removedToast: (u: string) => `Quitaste a @${u} de tus seguidores`,
  unfollowTitle: (u: string) => `¿Dejar de seguir a @${u}?`,
  menu: (u: string) => `Más opciones para @${u}`,
  empty: { seguidores: "Todavía nadie sigue esta cuenta.", siguiendo: "Esta cuenta todavía no sigue a nadie." },
  emptyMine: { seguidores: "Todavía nadie te sigue. Califica lugares y la gente te irá encontrando.", siguiendo: "Todavía no sigues a nadie. Busca a tus amigos por su nombre." },
  noMatch: (q: string) => `Nadie con “${q}” en esta lista.`,
  noPeople: (q: string) => `Nadie con “${q}” todavía.`,
  loading: "Cargando…",
  failed: "No se pudo cargar. Intenta de nuevo.",
  retry: "Reintentar",
  close: "Cerrar",
  back: "Regresar al perfil",
  seeAll: "Ver todas las personas",
  peopleCount: (n: number) => (n === 1 ? "1 persona" : `${n} personas`),
};

// Lugares de Google Maps que todavía no están en SpotMyBrew.
export const GOOGLE = {
  title: "EN GOOGLE MAPS",
  searching: "Buscando en Google Maps…",
  add: "Agregar",
  adding: "Agregando…",
  added: (name: string) => `Agregamos ${name} a SpotMyBrew`,
  loginToAdd: "Entra para agregarlo y calificarlo",
  preview: "Todavía no está en SpotMyBrew.",
  notHere: "¿No está? Agrégalo",
  failed: "No se pudo agregar. Intenta de nuevo.",
};

// Likes en las calificaciones.
export const LIKES = {
  like: "Me gusta",
  unlike: "Quitar me gusta",
  count: (n: number) => (n === 1 ? "A 1 persona le gustó" : `A ${n} personas les gustó`),
  title: "Les gustó",
  empty: "Todavía no le gusta a nadie.",
  failed: "No se pudo guardar tu like. Intenta de nuevo.",
};

// Favoritos (privados): lugares y bebidas guardados.
export const FAVS = {
  save: "Guardar en favoritos",
  saved: "En favoritos",
  title: "FAVORITOS",
  places: "Lugares",
  drinks: "Bebidas",
  filter: "Mis favoritos",
  emptyPlaces: "Guarda lugares con el marcador para tenerlos a la mano.",
  emptyDrinks: "Guarda tus bebidas favoritas desde el menú de cada lugar.",
  emptyMap: "Aún no guardas lugares. Usa el marcador en la ficha de cualquier lugar.",
  failed: "No se pudo guardar. Intenta de nuevo.",
  more: "Ver más",
};

// Feed de Amigos: solo follows mutuos.
export const FRIENDS = {
  empty: "Aquí salen tus amigos: personas que sigues y te siguen.",
  emptyHint: "Sigue a gente del feed de la ciudad; cuando te sigan de vuelta, sus calificaciones salen aquí.",
  emptyCta: "Ver lo que pasa cerca",
};

// Reportar, bloquear y eliminar cuenta.
export const SAFETY = {
  checkinMenu: "Más opciones del check-in",
  profileMenu: (u: string) => `Más opciones para @${u}`,
  reportCheckin: "Reportar check-in",
  reportUser: "Reportar usuario",
  reportCheckinTitle: "Reportar este check-in",
  reportUserTitle: "Reportar a este usuario",
  reportLead: "Tu reporte es anónimo para la otra persona. Lo revisamos en menos de 24 horas y quitamos lo que rompa las reglas.",
  reasonLegend: "Motivo del reporte",
  reasons: {
    spam: { label: "Spam", hint: "Publicidad, enlaces o calificaciones falsas" },
    ofensivo: { label: "Ofensivo", hint: "Insultos, acoso, odio o amenazas" },
    inapropiado: { label: "Inapropiado", hint: "Contenido sexual, violento o que no tiene que ver con el lugar" },
    otro: { label: "Otro", hint: "Cuéntanos en los detalles" },
  },
  detailsLabel: "Detalles (opcional)",
  detailsPlaceholder: "¿Qué pasó?",
  send: "Enviar reporte",
  sending: "Enviando…",
  cancel: "Cancelar",
  reported: "Gracias. Revisamos los reportes en menos de 24 h.",
  failed: "No se pudo completar. Intenta de nuevo.",
  block: "Bloquear",
  blocking: "Bloqueando…",
  unblock: "Desbloquear",
  blockTitle: (u: string) => `¿Bloquear a @${u}?`,
  blockEffects: [
    "Dejas de ver sus check-ins y sus avisos.",
    "Dejan de seguirse los dos, y no podrán volver a seguirse mientras siga bloqueado.",
    "No le avisamos que lo bloqueaste. Puedes desbloquearlo cuando quieras.",
  ],
  blockedNote: "Bloqueaste a esta persona. No ves sus check-ins ni sus avisos.",
  blockedToast: (u: string) => `Bloqueaste a @${u}`,
  unblockedToast: (u: string) => `Desbloqueaste a @${u}`,
  dangerZone: "ZONA DE PELIGRO",
  deleteLead: "Borra tu cuenta y todo lo que has publicado. No se puede deshacer.",
  deleteAccount: "Eliminar mi cuenta",
  deleteTitle: "¿Eliminar tu cuenta para siempre?",
  deleteWhat: "Se borra de inmediato y no se puede recuperar:",
  deleteItems: [
    "Tu perfil: @usuario, nombre, foto y correo.",
    "Todas tus calificaciones, notas y fotos.",
    "A quién sigues y quién te sigue.",
    "Tus avisos y tus sesiones en todos tus dispositivos.",
  ],
  deleteKeeps: "Los lugares y bebidas que diste de alta se quedan en el mapa, sin tu nombre, y sus promedios se recalculan sin tus calificaciones.",
  deleteType: (w: string) => `Escribe ${w} para confirmar`,
  deleteForever: "Eliminar",
  deleting: "Eliminando…",
  deletedToast: "Tu cuenta y tus datos se eliminaron. Gracias por haber sido parte.",
};

// Páginas legales y de soporte.
export const LEGAL = {
  navLabel: "Legal y ayuda",
  privacy: "Privacidad",
  terms: "Términos",
  support: "Soporte",
  email: "hola@spotmybrew.com",
  updated: "1 de diciembre de 2026",
};
