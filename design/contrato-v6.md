# SpotMyBrew — contrato v6 (push, idiomas, superadmin, comentarios, repost, feed "Para ti")

JSON snake_case. Errores como hoy. Versión de apps de este lote: **1.3.0** (iOS build 10, Android versionCode 8).
Las apps viejas (≤ 1.2.x) deben seguir funcionando: no romper formas ni scopes existentes, solo agregar.

## 0. Decisiones del dueño
- Push "alguien subió algo" = solo **amigos (follow mutuo)**.
- Comentarios: el autor los habilita en Configuración → Privacidad → Comentarios (default **apagado**). Si están habilitados, comenta **cualquier usuario con cuenta** (no bloqueado / no baneado).
- Repost: puedes repostear lo de cualquiera (no hace falta ser amigos). No puedes repostear lo tuyo.
- Inicio = **un solo feed "Para ti"** (se quitan las pestañas Amigos/Cerca).
- Idiomas: arquitectura i18n donde agregar un idioma = agregar un archivo de traducciones por plataforma y registrarlo en una lista. Se entrega **es** (default/fuente) y **en**. El contenido de usuarios NO se traduce.
- Superadmin: `spotmybrew.com/superadmin`, solo para los correos en `ENV["SUPERADMIN_EMAILS"]` (el dueño lo pone en DO). Solo web.

## 1. Configuración del usuario
`GET /v1/me/settings` / `PATCH /v1/me/settings` (auth):
```json
{
  "locale": "es",
  "comments_enabled": false,
  "push": { "follow": true, "like": true, "comment": true, "repost": true, "friend_post": true, "claim": true }
}
```
- `locale` ∈ `SUPPORTED_LOCALES` (API: `es`, `en`; lista en un solo lugar). PATCH parcial (solo las llaves que mandes).
- `GET /v1/me` agrega `locale` y `comments_enabled`.
- `GET /v1/locales` (público) → `{ items: [{ code: "es", name: "Español" }, { code: "en", name: "English" }], default: "es" }` para que los clientes sepan qué ofrecer (los clientes igual traen su lista local).
- El API responde mensajes de error, correos y push en el idioma del usuario (o `Accept-Language` sin sesión). Rails I18n con `config/locales/es.yml`, `en.yml`.

## 2. Push notifications
### Dispositivos
- `POST /v1/devices { token, platform: "ios"|"android", environment: "sandbox"|"production" (solo iOS), app_version, locale }` (auth) → 201. Upsert por token (si el token era de otro usuario, se reasigna).
- `DELETE /v1/devices/:token` (auth) → 204. Los clientes lo llaman al cerrar sesión. Borrar cuenta / ban borra sus devices.
### Envío
- Cada notificación in-app nueva (kinds abajo) encola un push si el destinatario tiene ese kind prendido en `push` y tiene devices. Cola: ActiveJob (hoy `:async`; está bien).
- iOS: APNs HTTP/2 con token (.p8). ENV: `APNS_KEY` (contenido del .p8), `APNS_KEY_ID`, `APNS_TEAM_ID` (N7C26WC5U7), `APNS_TOPIC` (com.spotmybrew.app). `environment` del device decide host sandbox/producción.
- Android: FCM HTTP v1. ENV: `FCM_PROJECT_ID`, `FCM_SERVICE_ACCOUNT_JSON` (JSON completo).
- Si faltan las ENV de una plataforma: no se envía, se registra una vez en el log, nada truena.
- Token inválido (APNs 410/BadDeviceToken, FCM UNREGISTERED/INVALID_ARGUMENT) → se borra el device.
- Tabla `push_deliveries` (notification_id, device_id, platform, status sent|failed|skipped, error, created_at) para el superadmin.
- Payload: título "SpotMyBrew", cuerpo = el copy de la notificación en el idioma del destinatario, `badge` = unread_count (iOS), data `{ notification_id, kind, target: { type: "checkin"|"user"|"cafe", id | username } }` para abrir la pantalla correcta.
### Kinds (in-app + push)
| kind | cuándo | target | copy es |
| --- | --- | --- | --- |
| follow (existe) | te siguen | user | "@ana te empezó a seguir" |
| like (existe) | like a tu calificación | checkin | "@ana le dio like a tu calificación de Latte en Café X" |
| claim (existe) | reclamo aprobado/rechazado | cafe | ya definido en v5 |
| comment (nuevo) | comentan tu calificación | checkin | "@ana comentó tu calificación en Café X: “texto…”" (60 chars) |
| repost (nuevo) | repostean tu calificación | checkin | "@ana reposteó tu calificación en Café X" |
| friend_post (nuevo) | un amigo (mutuo) publica | checkin | "@ana calificó Latte en Café X ★ 4.5" |
- Dedupe: like y repost por (actor, checkin) como hoy; comment una por comentario; friend_post una por check-in por destinatario.
- Los clientes siguen ignorando kinds desconocidos.

## 3. Comentarios
- `users.comments_enabled` (bool, default false). `comments` (checkin_id, user_id, body ≤ 500, created_at), `checkins.comments_count` (recalculado en after_create/after_destroy como el resto).
- `GET /v1/checkins/:id/comments?before=` (público) → `{ items: [comment], next_before }`, **más viejos primero** dentro de la página (orden de conversación), 30 por página. Si el autor tiene comentarios apagados igual se pueden leer los existentes (pero no crear nuevos).
- `POST /v1/checkins/:id/comments { body }` (auth) → 201 comment. 422 `"Los comentarios están desactivados"` si el autor no los habilitó; 422 si hay bloqueo en cualquier dirección. rate_limit 30/10min.
- `DELETE /v1/comments/:id` → 204 si eres el autor del comentario, el autor del post, o admin.
- `POST /v1/reports` acepta `target_type: "comment"`. Admin/superadmin los ven y pueden borrarlos.
- comment json: `{ id, body, created_at, user, can_delete (con sesión) }`.
- checkin json agrega: `comments_count`, `comments_enabled` (setting del autor).

## 4. Repost
- `reposts` (user_id, checkin_id, created_at, unique), `checkins.reposts_count`.
- `POST /v1/checkins/:id/repost` / `DELETE /v1/checkins/:id/repost` (auth) → `{ reposted, reposts_count }`. 422 si es tuyo o hay bloqueo.
- checkin json agrega `reposts_count` y, con sesión, `reposted`.
- `GET /v1/users/:username/checkins` incluye sus reposts mezclados por fecha (item con `reposted_by` = ese usuario).

## 5. Feed "Para ti"
`GET /v1/feed?scope=for_you&lat=&lng=&cursor=` (auth; sin sesión = como `nearby`):
- Une: tus check-ins + los de gente que sigues + reposts hechos por gente que sigues + **todo check-in de lugares a ≤ 50 km** de lat/lng (sin lat/lng: Tijuana como hoy). Sin bloqueados/baneados. Sin duplicados (si un check-in llega por varias vías, sale una vez, con la razón más fuerte: own > friend > following > repost > nearby).
- Orden: fecha del evento (check-in o repost) desc.
- Respuesta: `{ items: [checkin + { feed_id, feed_reason: "own"|"friend"|"following"|"repost"|"nearby", reposted_by: user|null }], next_cursor, area_name }`. `next_cursor` opaco (string). 20 por página.
- `scope=friends|nearby|city` siguen funcionando igual para apps viejas.
- "Personas relevantes / sugerencias": fuera de alcance (después).

## 6. Superadmin (solo web)
- `users.superadmin` se calcula: email ∈ `SUPERADMIN_EMAILS`. `GET /v1/me` agrega `superadmin: true|false` (solo true para esos correos). Superadmin también es admin.
- Todo bajo `/v1/superadmin/*` → 404 (no 403) si no eres superadmin, para no revelar que existe.
- `GET /v1/superadmin/overview?days=30` → totales (users, active_7d, active_30d, checkins, comments, reposts, likes, cafes, drinks, photos, devices ios/android, push sent/failed 24h, open_reports, pending_claims) + series por día (signups, checkins, comments, reposts, likes, places_added, active_users) + top ciudades/países por check-ins + top lugares + top usuarios.
- Tablas paginadas (`?q=&before=&sort=`), con TODOS los campos (incluye email, locale, last_seen (sessions.last_used_at), devices, admin, superadmin, banned_at, created_at):
  `GET /v1/superadmin/{users,checkins,comments,reposts,likes,follows,cafes,drinks,claims,reports,admin_actions,devices,push_deliveries,notifications,sessions}`.
  Detalle: `GET /v1/superadmin/users/:id` (perfil + sus devices, sesiones, check-ins, comentarios, reportes hechos/recibidos, acciones de admin).
- Acciones: todo lo de `/v1/admin/*` + `POST/DELETE /v1/superadmin/users/:id/admin` (dar/quitar admin), `DELETE /v1/superadmin/sessions/:id` (cerrar una sesión), `DELETE /v1/superadmin/comments/:id`, `POST /v1/superadmin/push_test { user_id }` (manda un push de prueba). Todo se registra en admin_actions.
- Nunca exponer `token_digest`, códigos de login, ni secretos.

## 7. Clientes
### Todos (iOS, Android, Web)
- **Idioma**: textos en archivos de traducción (iOS String Catalog `Localizable.xcstrings`; Android `res/values/strings.xml` (es) + `values-en`; Web diccionarios `messages/es.json`, `en.json`). Lista de idiomas en un solo lugar. Primer arranque (onboarding, antes del email): elegir idioma (preseleccionado el del sistema si está soportado). Cambiable en Configuración → Idioma (cambia al instante, sin reiniciar). Se sincroniza con `PATCH /v1/me/settings { locale }` al entrar y al cambiar. Fechas/números en ese locale.
- **Configuración** (nueva pantalla; en móvil desde Perfil → engrane; en web `/configuracion`): Idioma · Notificaciones (switch por kind: Nuevos seguidores, Likes, Comentarios, Reposts, Publicaciones de amigos, Reclamos de lugar) · Privacidad → Comentarios → "Habilitar comentarios en mis posts" · (móvil) Face ID / huella · Cuenta (cerrar sesión, eliminar cuenta, legales). "Editar perfil" se queda para foto/@usuario.
- **Feed Inicio**: un solo "Para ti" con `scope=for_you` y `cursor`. Tarjeta muestra "↻ @ana reposteó" arriba cuando `reposted_by`. Botones en la tarjeta: like · comentar (si `comments_enabled` o `comments_count > 0`; muestra el número) · repost (no en lo tuyo).
- **Comentarios**: hoja/página de comentarios del check-in (lista + caja de texto si están habilitados; "Los comentarios están desactivados" si no). Borrar (si `can_delete`), reportar.
- Notificaciones in-app: kinds comment, repost, friend_post; tocar abre el check-in (o su hoja de comentarios).
### Móvil (iOS, Android)
- Push: pedir permiso después del login con una pantalla previa ("Te avisamos cuando te sigan, den like o comenten") — no al abrir la app en frío. Registrar token con `POST /v1/devices`; actualizarlo si cambia; `DELETE` al cerrar sesión. Tocar un push abre la pantalla del `target`. Badge = unread.
- iOS: capability Push Notifications (entitlement `aps-environment`), `environment` sandbox en Debug / production en Release.
- Android: Firebase Cloud Messaging. Necesita `google-services.json` del dueño: el build debe compilar SIN ese archivo (push desactivado) y activarse cuando exista. Android 13+: permiso POST_NOTIFICATIONS. Canal de notificaciones.
### Web
- `/superadmin` (solo si `me.superadmin`; si no, 404): Resumen con gráficas de las series, totales y tops; pestañas para cada tabla con búsqueda, orden y paginado; detalle de usuario; acciones (dar/quitar admin, banear, borrar, cerrar sesión, push de prueba) con confirmación. Diseño Night Roast, escritorio.
- Sin push web en este lote.

## Notas del API

- **Idioma (§1)**: el idioma de cada request es `users.locale` → `Accept-Language` (por calidad; `en-US` = `en`) → `es`. Aplica a errores (también 401/404/429), mensajes de validación, push y el correo del código. Los correos internos a moderación (`REPORTS_EMAIL`) siguen en español. La lista vive en `Spotmybrew::SUPPORTED_LOCALES` (`config/application.rb`) y cada idioma en `config/locales/<código>.yml` (`locale_name` es el nombre que sale en `/v1/locales`). **Cambio visible**: los mensajes de validación en español ahora traducen el atributo ("Usuario debe tener…" en vez de "Username debe tener…").
- **Configuración (§1)**: `GET /v1/me/settings` y `GET /v1/me` regresan en `locale` el idioma efectivo (el guardado o, si nunca lo guardó, el del request). `PATCH` normaliza (`en-US` → `en`); idioma no soportado → 422 "Idioma no disponible"; booleanos aceptan `true/false` (o `"1"/"0"`), otro valor → 422; llaves de `push` desconocidas se ignoran; la respuesta ya sale en el idioma nuevo. `GET /v1/me` agrega `locale`, `comments_enabled` y `superadmin`.
- **Dispositivos (§2)**: `POST /v1/devices` → 201 `{ id, platform, environment, app_version, locale, created_at }` (no regresa el token). iOS sin `environment` = `production`; en Android `environment` se ignora (null). `DELETE /v1/devices/:token` es idempotente y solo borra los tuyos (el token va URL-encoded; puede traer `:`).
- **Push (§2)**: solo avisos nuevos mandan push (el dedupe que solo "toca" uno existente no). No se manda si el actor está baneado o bloqueado. Idioma: el del usuario → el `locale` del device → `es`. APNs: `{ aps: { alert: { title, body }, badge, sound: "default" }, notification_id, kind, target }`. FCM: `notification { title, body }` + `data` (todo string): `notification_id`, `kind`, `target` (JSON en string) y aplanado `target_type`, `target_id`, `target_username` (follow), `target_comment_id` (comment); `android.priority = HIGH`, sin `channel_id` (la app define su canal default en el manifest). `target`: follow → `{ type: "user", id, username }`; like/repost/friend_post → `{ type: "checkin", id }`; comment → `{ type: "checkin", id, comment_id }`; claim → `{ type: "cafe", id }`. Token inválido: APNs 410 o `BadDeviceToken`/`Unregistered`/`DeviceTokenNotForTopic`/`ExpiredToken`; FCM `UNREGISTERED`, y `INVALID_ARGUMENT` **solo si Google dice que es el token** (desviación: un payload mal formado no borra todos los Android). `push_deliveries` agrega `user_id`; `error` = `not_configured` (skipped) o `invalid_token: …`. Sin gems de JWT/Google: los JWT (ES256/RS256) se firman con OpenSSL y el HTTP/2 lo hace `httpx`. `APNS_KEY` acepta saltos de línea reales o `\n` literales.
- **Avisos (§2)**: `subject` de comment = el del check-in + `comment: { id, body }` (el aviso se borra si se borra el comentario); repost y friend_post = el del check-in (como like). `friend_post` se genera en segundo plano al publicar, solo a amigos (follow mutuo), uno por check-in y destinatario.
- **Comentarios (§3)**: `body` se recorta (strip), 1..500. Leer es público; el check-in de un baneado → 404 (salvo admin). La lista oculta comentarios de baneados y, con sesión, de usuarios con bloqueo en cualquier dirección (`comments_count` cuenta todos). Sin permiso para borrar → 403 "No puedes borrar este comentario". Admin que borra uno ajeno → `admin_actions.delete_comment`. Rate limit 30/10 min → 429. Bloquear no borra comentarios existentes. Reportes: `target_type: "comment"`; en `/v1/admin/reports` el `target` es el comment JSON + `checkin_id`; `review remove` borra el comentario, `ban` banea a su autor.
- **Repost (§4)**: POST/DELETE regresan 200 siempre (idempotentes), 404 si el check-in no existe o su autor está baneado (POST). Bloquear borra los reposts entre los dos y sus avisos (como los likes). Perfil: `GET /v1/users/:username/checkins` sin `before` mezcla check-ins y reposts con `cursor`/`next_cursor`; cada item trae `feed_id` y `reposted_by`; también trae `next_before` (id del último check-in propio de la página) para apps ≤ 1.2. Con `before` es la lista anterior (solo sus check-ins por id). Si tú lo bloqueaste → `items: []`.
- **Extra — `GET /v1/checkins/:id`** (público, rate limit 300/min por IP): el check-in con la misma forma que en los feeds (con sesión trae `liked` y `reposted`), para abrirlo desde un push o un aviso. 404 si no existe, si su autor está baneado o si hay un bloqueo en cualquier dirección con quien lo pide.
- **Para ti (§5)**: cada check-in sale por una sola vía (las ramas se excluyen entre sí, así el cursor nunca repite): own; friend/following (autores que sigo); repost (reposts de gente que sigo de check-ins que no son míos ni de gente que sigo; `reposted_by` = el repost más reciente); nearby (el resto). Bloqueos en **cualquier** dirección y baneados fuera (autores y quien repostea). `feed_id` = `c<checkin_id>` o `r<repost_id>`. `radius_km` opcional (1..200, default 50) y `city` sin lat/lng, como `nearby`. Cursor inválido = primera página. Sin sesión: solo la rama nearby con la misma forma (`feed_reason: "nearby"`, `next_cursor`). `area_name` igual que `nearby`.
- **Superadmin (§6)**: superadmin también es admin (puede usar `/v1/admin/*` y no se le puede banear/borrar desde ahí). `overview?days=` (1..365, default 30, días en America/Tijuana) → `{ days, totals: { users, banned_users, admins, active_7d, active_30d, checkins, comments, reposts, likes, follows, cafes, drinks, photos, devices: { ios, android }, push_24h: { sent, failed, skipped }, open_reports, pending_claims }, series: [{ date, signups, checkins, comments, reposts, likes, places_added, active_users }], top_cities: [{ city_name, country_code, checkins }], top_countries: [{ country_code, checkins }], top_places, top_users }`. `active_7d/30d` = usuarios distintos con sesión usada en esa ventana (`last_used_at` se actualiza a lo más cada hora); `active_users` por día = usuarios distintos que entraron, calificaron, dieron like, comentaron, repostearon o siguieron a alguien ese día.
- **Tablas del superadmin**: `{ items, next_before, sorts }`, 50 por página. `sort=newest` (default) pagina por id (`before` = id); `oldest` y los demás (`users`: checkins, cafes; `checkins`: rating, likes, comments, reposts; `cafes`: checkins, rating, score; `drinks`: checkins, rating; `sessions`: last_used) paginan por posición con `next_before` opaco (`"o50"`): pásalo tal cual. `q` busca sin distinguir mayúsculas en las columnas de texto y usernames/emails. Los tokens de devices salen recortados (12 caracteres + "…"); sesiones sin `token_digest`; `login_codes` no existe. Detalle `GET /v1/superadmin/users/:id` → `{ user, devices, sessions, checkins, comments, reposts, reports_made, reports_received, admin_actions }` (50 de cada uno). Acciones: `POST|DELETE …/users/:id/admin` → `{ ok, admin }` (quitártelo a ti → 422; un superadmin sigue siendo admin por el env); `DELETE …/sessions/:id` y `…/comments/:id` → 204; `POST …/push_test { user_id }` es síncrono → `{ devices, results: [{ device_id, platform, status, error }] }`. Bitácora: `grant_admin`, `revoke_admin`, `delete_session`, `delete_comment`, `push_test`.
- **ENV que pone el dueño en DO**: `SUPERADMIN_EMAILS`, `APNS_KEY`, `APNS_KEY_ID`, `APNS_TEAM_ID`, `APNS_TOPIC`, `FCM_PROJECT_ID`, `FCM_SERVICE_ACCOUNT_JSON`. Sin ellas todo funciona y los push quedan como `skipped`.
