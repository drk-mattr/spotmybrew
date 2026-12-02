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
};

export type Me = User & { email: string; needs_username: boolean; unread_notifications?: number };

// GET /v1/notifications. actor.following = si yo ya sigo a esa persona. Kinds desconocidos se ignoran.
export type NotificationKind = "follow";
export type AppNotification = {
  id: number;
  kind: NotificationKind | (string & {});
  created_at: string;
  read: boolean;
  actor: User;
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
};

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
};

export type Page<T> = { items: T[]; next_before: number | null };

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
};

// Bebida del menú de un lugar (GET /v1/cafes/:id/drinks, /v1/drinks/search).
export type Drink = { id: number; name: string; category: Kind; rating_avg: number | null; checkins_count: number };
export type DrinkResult = { drink: Drink; cafe: Cafe };
export type DrinkSuggestion = { name: string; places_count: number };
