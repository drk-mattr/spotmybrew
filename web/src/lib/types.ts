import type { Kind } from "@/lib/kinds";

export type User = {
  id: number;
  username: string | null;
  display_name: string | null;
  avatar_url?: string;
  checkins_count: number;
  cafes_count: number;
  following_count: number;
  followers_count: number;
  following?: boolean;
  // Solo con sesión y en perfiles ajenos: si yo bloqueé a esta persona.
  blocked?: boolean;
  // Con sesión, en listas de personas: si esta persona me sigue.
  follows_you?: boolean;
  // En listas de seguidores / siguiendo: cursor para la siguiente página.
  follow_id?: number;
};

// admin: solo en GET /v1/me (contrato v5). Nunca sale en usuarios públicos.
export type Me = User & { email: string; needs_username: boolean; unread_notifications?: number; admin?: boolean };

// GET /v1/notifications. actor.following = si yo ya sigo a esa persona. Kinds desconocidos se ignoran.
export type NotificationKind = "follow" | "like" | "claim";
// subject de una notificación "like": la calificación que le gustó a alguien.
export type LikeSubject = { type: "checkin"; id: number; cafe: { id: number; name: string; kind?: Kind }; drink: string | null; rating: number; photo_url: string | null };
// subject de una notificación "claim": el lugar que reclamaste y cómo quedó la solicitud.
export type ClaimSubject = { type: "cafe"; id: number; name: string; kind?: Kind; status: "approved" | "rejected" | (string & {}) };
export type AppNotification = {
  id: number;
  kind: NotificationKind | (string & {});
  created_at: string;
  read: boolean;
  actor: User | null;
  subject: null | Record<string, unknown>;
};
export type NotificationsPage = { items: AppNotification[]; next_before: number | null; unread_count: number };

export type Cafe = {
  id: number;
  kind: Kind;
  place_id: string | null;
  name: string;
  address: string | null;
  lat: number;
  lng: number;
  city: string;
  rating_avg: number | null;
  checkins_count: number;
  score: number | null;
  distance_m: number | null;
  rank?: number | null;
  photo_url?: string | null;
  // Con sesión: si lo guardé en favoritos.
  favorited?: boolean;
  // Ciudad para mostrar ("Phoenix") y país ("US").
  city_name?: string | null;
  country_code?: string | null;
  // Contrato v5: dueño verificado y datos que él mismo edita.
  claimed?: boolean;
  owner?: User | null;
  // Con sesión: mi solicitud para este lugar y si lo puedo editar (dueño o admin).
  my_claim?: ClaimStatus | null;
  can_edit?: boolean;
  description?: string | null;
  website?: string | null;
  instagram?: string | null;
  phone?: string | null;
};

export type ClaimStatus = "pending" | "approved" | "rejected";

// Resultado de /v1/places: puede ser un lugar que aún no está en nuestra base (id null).
export type Place = {
  id: number | null;
  kind: Kind;
  place_id: string | null;
  name: string;
  address: string | null;
  lat: number;
  lng: number;
  rating_avg: number | null;
  checkins_count: number;
  distance_m: number | null;
};

export type Checkin = {
  id: number;
  rating: number;
  drink: string | null;
  drink_id?: number | null;
  note: string | null;
  photo_url?: string;
  created_at: string;
  user: { id: number; username: string | null; display_name: string | null; avatar_url?: string };
  cafe: { id: number; kind?: Kind; name: string; rating_avg: number | null };
  likes_count?: number;
  // Solo con sesión: si ya le di like.
  liked?: boolean;
};

export type Page<T> = { items: T[]; next_before: number | null; area_name?: string | null };
// GET /v1/cafes/top: area_name = ciudad más común entre los resultados (o null).
export type TopResult = { items: Cafe[]; area_name?: string | null };

// GET /v1/cafes/map: versión ligera para el mapa público. rank es la posición dentro de su kind.
export type MapCafe = {
  id: number;
  kind: Kind;
  name: string;
  address: string | null;
  lat: number;
  lng: number;
  rating_avg: number | null;
  checkins_count: number;
  // Posición dentro de su kind; null si el lugar llega por una bebida y aún no tiene calificación.
  rank: number | null;
  photo_url: string | null;
  // Solo en búsquedas por radio (lat, lng, radius_m).
  distance_m?: number;
  favorited?: boolean;
  city_name?: string | null;
};

// GET /v1/cafes/map con lat, lng y radius_m: todos los lugares dentro del círculo, ordenados por distancia.
export type AreaResult = { items: MapCafe[]; center: { lat: number; lng: number }; radius_m: number };

// Bebida del menú de un lugar (GET /v1/cafes/:id/drinks, /v1/drinks/search).
export type Drink = { id: number; name: string; category: Kind; rating_avg: number | null; checkins_count: number; favorited?: boolean };
export type DrinkResult = { drink: Drink; cafe: Cafe };
export type DrinkSuggestion = { name: string; places_count: number };

// GET /v1/me/favorites (sin type): primeros 30 de cada uno.
export type Favorites = { cafes: (Cafe & { favorited_at?: string })[]; drinks: (DrinkResult & { favorited_at?: string })[] };

// ───── Admin (contrato v5) ─────
export type AdminSummary = { open_reports: number; pending_claims: number; users: number; cafes: number; checkins: number; checkins_today: number };
export type AdminUser = User & { email?: string; admin?: boolean; banned_at?: string | null; created_at?: string };
export type AdminReport = {
  id: number;
  reason: string;
  details: string | null;
  created_at: string;
  reviewed_at: string | null;
  reporter: User | null;
  reports_count: number;
  target_type: "checkin" | "user";
  target: Checkin | AdminUser | null;
};
export type Claim = {
  id: number;
  status: ClaimStatus;
  role: string | null;
  contact_phone: string | null;
  message: string | null;
  created_at: string;
  reviewed_at: string | null;
  reject_reason: string | null;
  cafe: { id: number; name: string; kind?: Kind; address: string | null; city_name?: string | null };
  user?: AdminUser | null;
};
