import type { Kind } from "@/lib/kinds";
import type { Mention } from "@/lib/mentions";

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
  // Contrato v10: cuenta privada, estado de mi seguimiento hacia ella y si no puedo ver su contenido (solo en
  // GET /v1/users/:username).
  private?: boolean;
  follow_status?: FollowStatus;
  locked?: boolean;
};

export type FollowStatus = "none" | "requested" | "following";
// Estado de seguimiento con APIs viejas (sin follow_status): sale de `following`.
export const followStatusOf = (u: Pick<User, "follow_status" | "following">): FollowStatus => u.follow_status ?? (u.following ? "following" : "none");

// admin: solo en GET /v1/me (contrato v5). Nunca sale en usuarios públicos.
// Contrato v6: locale, comments_enabled y superadmin (solo true para SUPERADMIN_EMAILS).
export type Me = User & {
  email: string;
  needs_username: boolean;
  unread_notifications?: number;
  // Contrato v7: conversaciones con no leídos en la bandeja (inbox).
  unread_messages?: number;
  admin?: boolean;
  superadmin?: boolean;
  locale?: string | null;
  comments_enabled?: boolean;
  // Contrato v8: link para invitar (https://spotmybrew.com/i/<username>) y cuántos se unieron con él.
  invite_url?: string | null;
  invited_count?: number;
  // Contrato v10: solicitudes para seguirme pendientes.
  pending_follow_requests?: number;
};

// GET /v1/me/follow_requests y GET /v1/me/blocks (contrato v10).
export type FollowRequest = { id: number; user: User; created_at: string };
export type FollowRequestsPage = { items: FollowRequest[]; next_before: number | null };
export type BlockedEntry = { user: User; blocked_at: string };
export type BlocksPage = { items: BlockedEntry[]; next_before: number | null };

// GET/PATCH /v1/me/settings (contrato v6; v8 agrega invite_joined).
export type PushKind = "message" | "follow" | "follow_request" | "invite_joined" | "like" | "comment" | "mention" | "repost" | "friend_post" | "claim";
export type Settings = { locale: string; comments_enabled: boolean; push: Partial<Record<PushKind, boolean>> };

// GET /v1/notifications. actor.following = si yo ya sigo a esa persona. Kinds desconocidos se ignoran.
export type NotificationKind = "follow" | "follow_request" | "follow_accepted" | "invite_joined" | "like" | "claim" | "comment" | "mention" | "repost" | "friend_post";
// subject de una notificación "like": la calificación que le gustó a alguien.
export type LikeSubject = { type: "checkin"; id: number; public_id?: string; cafe: { id: number; slug?: string; name: string; kind?: Kind }; drink: string | null; rating: number; photo_url: string | null };
// subject de comment / repost / friend_post (v6): el check-in. comment trae además el texto (body o comment.body).
// mention (v11): `note` si fue en la calificación; `mentioned_place` si mencionaron un lugar tuyo y no a ti.
export type CheckinSubject = LikeSubject & {
  body?: string | null;
  comment?: { id: number; body: string } | null;
  note?: string | null;
  mentioned_place?: { slug: string; handle: string; name: string } | null;
};
// subject de una notificación "claim": el lugar que reclamaste y cómo quedó la solicitud.
export type ClaimSubject = { type: "cafe"; id: number; slug?: string; name: string; kind?: Kind; status: "approved" | "rejected" | (string & {}) };
export type AppNotification = {
  id: number;
  kind: NotificationKind | (string & {});
  created_at: string;
  read: boolean;
  actor: User | null;
  subject: null | Record<string, unknown>;
  // Contrato v10, solo en kind follow_request: la solicitud para aprobar / rechazar (null si ya se resolvió).
  follow_request_id?: number | null;
};
export type NotificationsPage = { items: AppNotification[]; next_before: number | null; unread_count: number };

// GET /v1/suggestions (contrato v8): gente a seguir y por qué. mutuals: hasta 2 personas que tú sigues y la siguen.
export type SuggestionReason = "friends_of_friends" | "same_places" | "nearby" | "popular";
export type Suggestion = { user: User; reason: SuggestionReason | (string & {}); mutuals_count?: number; mutuals?: User[] };

export type Cafe = {
  id: number;
  slug?: string;
  // Contrato v11: @handle para mencionarlo ("cafe-imelda").
  handle?: string;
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
  slug?: string | null;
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
  public_id?: string;
  rating: number;
  drink: string | null;
  drink_id?: number | null;
  note: string | null;
  // Contrato v11: @menciones de la nota.
  mentions?: Mention[];
  photo_url?: string;
  created_at: string;
  user: { id: number; username: string | null; display_name: string | null; avatar_url?: string };
  cafe: { id: number; slug?: string; handle?: string; kind?: Kind; name: string; rating_avg: number | null };
  likes_count?: number;
  // Solo con sesión: si ya le di like.
  liked?: boolean;
  // Contrato v6: comentarios (setting del autor) y reposts.
  comments_count?: number;
  comments_enabled?: boolean;
  reposts_count?: number;
  // Solo con sesión: si ya lo reposteé.
  reposted?: boolean;
  // En el perfil (y en "Para ti"): quién lo reposteó.
  reposted_by?: Checkin["user"] | null;
  by_owner?: boolean;
};

// GET /v1/feed?scope=for_you: check-in + por qué sale. next_cursor es opaco.
export type FeedReason = "own" | "friend" | "following" | "repost" | "nearby";
export type FeedItem = Checkin & { feed_id?: string | number; feed_reason?: FeedReason | (string & {}) };
export type FeedPage = { items: FeedItem[]; next_cursor?: string | null; next_before?: number | null; area_name?: string | null };

// GET /v1/checkins/:id/comments (más viejos primero dentro de la página; next_before = página anterior).
export type Comment = { id: number; body: string; mentions?: Mention[]; created_at: string; user: Checkin["user"]; can_delete?: boolean };
export type CommentsPage = { items: Comment[]; next_before: number | string | null };

export type Page<T> = { items: T[]; next_before: number | null; area_name?: string | null };
// GET /v1/cafes/top: area_name = ciudad más común entre los resultados (o null).
export type TopResult = { items: Cafe[]; area_name?: string | null };

// GET /v1/cafes/map: versión ligera para el mapa público. rank es la posición dentro de su kind.
export type MapCafe = {
  id: number;
  slug?: string;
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
  target_type: "checkin" | "user" | "comment";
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
  cafe: { id: number; slug?: string; name: string; kind?: Kind; address: string | null; city_name?: string | null };
  user?: AdminUser | null;
};

// ───── Superadmin (contrato v6) ─────
// Formas tolerantes: el API puede agregar o cambiar llaves; la web pinta lo que llegue.
export type SuperTable =
  | "users" | "checkins" | "comments" | "reposts" | "likes" | "follows" | "cafes" | "drinks"
  | "claims" | "reports" | "admin_actions" | "devices" | "push_deliveries" | "notifications" | "sessions"
  | "conversations" | "stories";
export type SuperRow = { id?: number | string } & Record<string, unknown>;
// `sorts`: los órdenes que acepta esa tabla (el API los manda; si no, se usan los locales).
export type SuperPage = { items: SuperRow[]; next_before?: number | string | null; next_cursor?: string | null; sorts?: string[] };
// GET /v1/superadmin/overview?days=: totales, series por día y tops (cualquier forma razonable).
export type SuperOverview = Record<string, unknown>;
// GET /v1/superadmin/users/:id: perfil + listas relacionadas.
export type SuperUserDetail = Record<string, unknown> & { user?: SuperRow };
