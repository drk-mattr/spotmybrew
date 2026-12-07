# SpotMyBrew — contrato v10 (perfil privado, bloqueados, volver arriba)

JSON snake_case, errores como hoy, textos es/en en las tres capas. Solo se agrega: apps viejas (1.4.0) siguen funcionando (si no entienden `private`, ven listas vacías / errores manejados, nunca crash).

## 0. Decisiones del dueño (2026-12-07)
- Entra en **1.5.0** (aún no se sube): build nuevo encima del que haya en `ios/project.yml`.
- Perfil privado **como Instagram**: quien no te sigue ve foto, nombre, @, bio y números, pero no posts, fotos, stories, Destacadas, favoritos ni tus listas de seguidores/siguiendo. Seguirte pasa a ser **solicitud** que apruebas. Los que ya te seguían se quedan.
- Sus calificaciones **sí cuentan** para promedio/ranking de los lugares, pero **anónimas** (no se ve quién ni la foto) para quien no lo sigue.
- Cuentas nuevas empiezan **públicas**. Se cambia en Configuración → Privacidad → "Cuenta privada".
- Bloquear cuentas ya existe en el API (`POST/DELETE /v1/users/:username/block`); falta **ver bloqueados** y desbloquear desde Configuración, y el botón en todos los perfiles (web incluida).
- Volver arriba: tocar otra vez la pestaña activa (o doble tap) en **Inicio** → scroll hasta arriba + refrescar; en **Perfil** → scroll hasta arriba + refrescar. Igual en Buscar/Mapa si es fácil (solo scroll arriba).

## 1. API — cuenta privada
- `users.private` boolean default false. `PATCH /v1/me { private: true|false }`. Sale en `GET /v1/me` y en el user JSON público como `private`.
- User JSON (con sesión) agrega `follow_status`: `"none" | "requested" | "following"` (de ti hacia él) y, en tu propio `/v1/me`, `pending_follow_requests` (número).
- `follow_requests` (requester_id, target_id, created_at), único por par.
  - `POST /v1/users/:username/follow` a una cuenta privada que no sigues → crea solicitud → `{ status: "requested" }` (a pública sigue igual → `{ status: "following" }`; mantener la forma actual de la respuesta y solo agregar `status`).
  - `DELETE /v1/users/:username/follow` cancela la solicitud si existe (o deja de seguir como hoy).
  - `GET /v1/me/follow_requests?before=` → `{ items: [{ id, user, created_at }], next_before }`.
  - `POST /v1/me/follow_requests/:id/approve` → crea el follow, borra la solicitud, aviso kind `"follow_accepted"` al que pidió ("@x aceptó tu solicitud"). `POST …/decline` (o `DELETE`) → borra sin avisar.
  - Aviso kind `"follow_request"` al dueño ("@x quiere seguirte") con push (setting `follow_request`, prendido por defecto, junto al de follow). Al aprobarse, el aviso `follow_request` se borra o se marca resuelto.
  - Pasar de privada a pública **aprueba todas** las solicitudes pendientes (sin avisos masivos: un solo `follow_accepted` por persona está bien, o ninguno — documentar).
- **Quién puede ver** el contenido de una cuenta privada: ella misma, sus seguidores, admins. "Contenido" = check-ins, fotos, reposts que hizo, stories, Destacadas, favoritos, listas de seguidores/siguiendo, comentarios que hizo (en posts de otros se ven, porque el post es del otro — su comentario sale con su nombre; está bien como Instagram).
  - `GET /v1/users/:username` → 200 siempre (con `private`, números, `follow_status`, y `locked: true` si no puedes ver).
  - `GET /v1/users/:username/checkins|photos|favorites|followers|following|stories|highlights` → si `locked`: 403 `{ error: "Esta cuenta es privada", code: "private_account" }`.
  - Feeds ("Para ti", amigos, explorar), ficha del lugar (lista de calificaciones y fotos), búsqueda de check-ins/bebidas, foto de portada del lugar, top de lugares: excluir check-ins de cuentas privadas que no sigues. Promedios, conteos y score del lugar **sí** los incluyen.
  - `GET /v1/checkins/:id` de una privada que no sigues → 404 (igual que no existe). Comentar, dar like, repostear o compartir algo que no puedes ver → 404.
  - Reposts: los que hizo una cuenta privada solo los ven sus seguidores. Si una cuenta se vuelve privada, los reposts que otros hicieron de sus posts dejan de verse para quien no la sigue.
  - Mensajes `checkin` en el chat: si el receptor no puede ver el post → el mensaje trae `checkin: null` y `checkin_unavailable: true` (cliente muestra "Post no disponible").
  - Sugerencias y búsqueda de personas: las privadas sí salen (con candado).
  - Watchlist de cercanía (`friend`): sin cambio (solo usa a quien sigues).
- Superadmin: columna `private` en usuarios.

## 2. API — bloqueados
- `GET /v1/me/blocks?before=` → `{ items: [{ user, blocked_at }], next_before }` (30 por página). Desbloquear ya existe (`DELETE /v1/users/:username/block`).
- Bloquear también borra solicitudes de seguimiento pendientes en ambos sentidos.

## 3. Clientes (iOS y web)
- Configuración → Privacidad: interruptor "Cuenta privada" (explicación corta: "Solo tus seguidores aprobados ven tus posts, fotos y stories. Tus calificaciones siguen contando para el promedio de los lugares, sin tu nombre."). Al apagarlo: confirmar "Se aprobarán N solicitudes pendientes".
- Configuración → Privacidad → "Cuentas bloqueadas": lista con Desbloquear. Estado vacío.
- Perfil ajeno: menú "⋯" con Bloquear / Desbloquear (confirmación: "@x no podrá ver tu perfil ni escribirte. No le avisamos.") y Reportar. Botón Seguir muestra "Solicitado" si `follow_status == requested` (tocar → cancelar solicitud).
- Perfil privado bloqueado (`locked`): encabezado normal + candado "Esta cuenta es privada · Síguela para ver sus posts" en lugar de las pestañas.
- Avisos: kinds `follow_request` (con botones Aceptar / Rechazar en la fila y una entrada "Solicitudes (N)" arriba de la lista) y `follow_accepted`. Push setting `follow_request`.
- Badge de candado junto al nombre en listas/búsqueda cuando `private`.
- Volver arriba (iOS): tocar la pestaña activa → scroll a top animado + refresh (Inicio y Perfil); en pantallas empujadas dentro de la pestaña, primer toque hace pop a la raíz (comportamiento estándar), siguiente toque scroll arriba. Web: clic en "Feed"/logo estando en el feed → scroll arriba + recargar; clic en tu avatar/Perfil estando en tu perfil → scroll arriba.
- iOS: `store/app-store.md` What's New 1.5.0 agrega "Cuenta privada y cuentas bloqueadas".

## 4. Privacidad (web)
`/privacidad` y `/terminos`: cuenta privada (qué ven los demás; tus calificaciones cuentan anónimas en promedios), solicitudes de seguimiento, lista de bloqueados.

## Notas del API

- Migración `20261207000004_add_private_and_follow_requests` (aditiva): `users.private` boolean `NOT NULL DEFAULT false` y tabla `follow_requests (requester_id, target_id, created_at, updated_at)` con índice único por par y FK en cascada (borrar la cuenta borra sus solicitudes).
- **Regla central** (un solo lugar): `User.sharing_with(viewer)` / `User#content_visible_to?(viewer)` = la cuenta es pública, o es la tuya, o la sigues, o eres admin. `User.content_visible_to(viewer)` = eso + sin suspendidos + sin bloqueos en ningún sentido. `Checkin.visible_to` / `Checkin.visible_both_ways` / `Story.visible_to` / `Highlight.visible_to` ya la aplican, así que todo lo que las usaba quedó filtrado. **Promedios, conteos y score** (de lugares y bebidas, ranking, mapa) siguen contando a todas las cuentas (no usan esa regla).

### User JSON
- Todo user json (con o sin sesión, listas, avisos, superadmin) agrega **`private`** (bool).
- Con sesión y si no eres tú: **`follow_status`**: `"none" | "requested" | "following"` (junto a `following`, que sigue igual). En avisos (`actor`) también sale. Sin sesión no viene.
- `GET /v1/users/:username` → **siempre 200** (privada también) y agrega **`locked`** (bool: `true` si no puedes ver su contenido; sin sesión = `private`). `locked` solo sale en este endpoint; en listas se deduce con `private && follow_status != "following"` (y no eres tú).
- `GET /v1/me` (y `PATCH /v1/me`) agrega `private` y **`pending_follow_requests`** (número; sin cuentas suspendidas).
- `PATCH /v1/me { "private": true|false }` (también acepta `"true"/"false"/"1"/"0"`). Otro valor → 422 `{ "error": "private debe ser true o false" }`. No mandarlo no cambia nada. Nota: antes `PATCH /v1/me` ignoraba los campos vacíos; sigue igual para username/display_name/avatar.

### Cuenta privada: qué responde cada endpoint
Quien **puede** ver: ella misma, sus seguidores y admins. Para los demás (incluido sin sesión):
- `GET /v1/users/:u/checkins` (también con `before=`), `/stories`, `/highlights`, `/followers`, `/following` → **403** `{ "error": "Esta cuenta es privada", "code": "private_account" }` (en inglés "This account is private"). Bloqueo/suspendido sigue siendo 404 como hoy (se revisa antes). Sin sesión: `/checkins` da 403; los demás siguen dando 401 (piden sesión como antes).
- **No existen** `GET /v1/users/:u/photos` ni `/favorites`: las fotos salen de `/checkins` y los favoritos solo los ve su dueño (`GET /v1/me/favorites`), así que no hubo nada que cerrar ahí.
- `GET /v1/checkins/:id` → **404**. Comentar (`GET` y `POST /comments`), `POST /like`, `GET /likes`, `POST /repost`, `POST /share` sobre algo que no puedes ver → **404**. (`DELETE /like` y `DELETE /repost` siguen funcionando para deshacer.)
- Feeds (`for_you`, `city`, `nearby`, `friends`) y `GET /v1/cafes/:id/checkins` excluyen sus check-ins. `friends` es follow mutuo, así que ahí sí salen.
- **Foto de portada** del lugar (`photo_url` en ficha, top, mapa, búsqueda de bebidas, favoritos): **solo de cuentas públicas, para todos** (también para sus seguidores): la portada no depende de quién mira. Si el único con foto es privado, `photo_url: null`.
- **Reposts**: en el perfil y en "Para ti" no salen reposts de check-ins de cuentas que no puedes ver (aunque quien repostea sea pública). Los reposts que hizo una privada solo los ven sus seguidores (su perfil da 403 y la rama de reposts de "Para ti" solo usa gente que sigues).
- **Stories**: no salen en el rail (ni por cercanía); `GET /v1/stories/:id`, `view`, `reply` → 404. `GET /v1/highlights/:id` → 404.
- **Comentarios** que hizo en posts ajenos sí se ven (con su nombre), y sale en "likes" de posts ajenos.
- **Chat**: todo mensaje trae ahora **`checkin_unavailable`** (bool). En un mensaje `kind: "checkin"` no borrado cuya calificación no puedes ver (privada que no sigues, bloqueo, autor suspendido o check-in borrado) → `checkin: null` y `checkin_unavailable: true` → "Post no disponible". En el resto de mensajes, `false`. Compartir un post de una privada solo lo puede hacer quien lo ve (404 si no).
- **Búsqueda de personas** y **sugerencias**: las privadas sí salen (con `private: true`). En sugerencias, las privadas solo salen por `friends_of_friends` o `popular`, **no** por `same_places`/`nearby` (eso delataría dónde califican).
- Watchlist de cercanía: sin cambio. Avisos `friend_post`: sin cambio (solo van a amigos mutuos, que ya la siguen).
- Admins ven todo (no les aplica lo privado; bloqueos y suspendidos como siempre).

### Solicitudes de seguimiento
- `POST /v1/users/:u/follow` → **201** con el user json de siempre + **`status`**: a una privada que no sigues crea la solicitud (idempotente) → `"status": "requested"` (y `follow_status: "requested"`, `following: false`); a una pública (o si ya la sigues) → `"status": "following"`. Bloqueo o a ti mismo → 422 como hoy.
- `DELETE /v1/users/:u/follow` → 200 user json + `status` (`"none"`): deja de seguir **y** cancela la solicitud pendiente (borra su aviso).
- `GET /v1/me/follow_requests?before=<id>` → `{ "items": [ { "id": 12, "user": <user json completo con follow_status/follows_you>, "created_at": "2026-12-07T20:00:00Z" } ], "next_before": 11 | null }`. 30 por página, más recientes primero, sin suspendidos.
- `POST /v1/me/follow_requests/:id/approve` → `{ "ok": true, "user": <user json de quien pidió> }`: crea el follow (sin aviso `follow` para ti, tú aprobaste), borra la solicitud y su aviso `follow_request`, y le llega `follow_accepted` a quien pidió.
- `POST /v1/me/follow_requests/:id/decline` **o** `DELETE /v1/me/follow_requests/:id` → `{ "ok": true }`: borra la solicitud y su aviso, sin avisar a nadie. Id que no es tuyo / ya resuelto → 404.
- **Avisos**: kind `"follow_request"` (actor = quien pide, `subject: null`, trae además **`follow_request_id`** para los botones Aceptar/Rechazar; `null` si ya se resolvió). Se **borra** al aprobar, rechazar, cancelar o bloquear (no se marca "resuelto"). Kind `"follow_accepted"` (actor = la cuenta que aceptó, `subject: null`). Push: "@x quiere seguirte" / "@x wants to follow you" y "@x aceptó tu solicitud" / "@x accepted your follow request"; `data.target = { type: "user", id, username }` del actor.
- Setting **`push.follow_request`** (default `true`) en `GET/PATCH /v1/me/settings`; controla el push de **los dos** kinds (`follow_request` y `follow_accepted`). Las apps 1.4.0 ignoran los kinds nuevos.
- **Privada → pública** aprueba todas las solicitudes pendientes: cada persona recibe **un solo** `follow_accepted` (con push si lo tiene prendido); la cuenta no recibe avisos `follow`. **Pública → privada** no saca a nadie: los que ya seguían se quedan.

### Bloqueados
- `GET /v1/me/blocks?before=<block_id>` (sesión; 401 sin ella) → `{ "items": [ { "user": <user json con blocked: true>, "blocked_at": "2026-12-07T20:00:00Z" } ], "next_before": 123 | null }`. 30 por página, el bloqueo más reciente primero. Sin cuentas suspendidas. Desbloquear: `DELETE /v1/users/:u/block` (ya existía).
- Bloquear borra también las solicitudes pendientes en los dos sentidos (con sus avisos).

### Superadmin
- `GET /v1/superadmin/users` (y el detalle) traen `private` en cada usuario (viene del user json). Sin filtro/orden extra.
