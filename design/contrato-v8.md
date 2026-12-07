# SpotMyBrew — contrato v8 (Destacadas, sugerencias, invitar amigos, limpieza de push)

JSON snake_case, errores como hoy, textos traducibles (es/en) en las tres capas (API `config/locales`, iOS String Catalog, web `messages/*.json`).
Las apps viejas (1.4.0) deben seguir funcionando: solo se agrega.

## 0. Decisiones del dueño (2026-12-07)
- **1.5.0** (iOS build 14). Android sigue en pausa.
- Lote: Destacadas de stories, sugerencias de gente a seguir, invitar amigos (link + universal links), borrar el registro de push a los 90 días.
- Instagram: **no entra** en este lote (el dueño todavía lo está pensando).
- Sin servicios externos nuevos.

## 1. Destacadas (highlights)
Como en Instagram: el autor junta stories suyas (vivas o archivadas) en colecciones con nombre que quedan fijas en su perfil.
- Tablas: `highlights` (user_id, title ≤ 30, cover_story_id (nullable, FK nullify), position int, created_at, updated_at) y `highlight_items` (highlight_id, story_id, position, created_at). Único (highlight, story). Máx 50 destacadas por usuario, 100 stories por destacada.
- Visibilidad: igual que stories → **solo usuarios con sesión**; bloqueos y baneos ocultan como siempre. Ver una story desde una destacada **no** cuenta como vista ni se puede contestar (solo el autor ve "Visto por" de la story original, igual que en el Archivo).
- Borrar una story la quita de sus destacadas; si era la portada, la portada pasa a la primera que quede (o null). Una destacada vacía se queda (el autor la borra).
- Solo móvil (como las stories). La web no muestra destacadas.

Endpoints (auth):
- `GET /v1/users/:username/highlights` → `{ items: [highlight] }` ordenadas por position. highlight: `{ id, title, cover_url (thumb de la portada), stories_count, updated_at }`.
- `GET /v1/highlights/:id` → `{ highlight, stories: [story] }` (story JSON de siempre, con `expired`). 404 si no la puedes ver.
- `POST /v1/highlights { title, story_ids: [..], cover_story_id? }` → 201 highlight. Las stories deben ser tuyas (422 si no).
- `PATCH /v1/highlights/:id { title?, cover_story_id?, add_story_ids?, remove_story_ids?, story_ids? (orden completo) }` → highlight.
- `PATCH /v1/me/highlights/order { ids: [..] }` → `{ ok: true }`.
- `DELETE /v1/highlights/:id` → 204 (no borra las stories).
- Story JSON del autor agrega `highlight_ids: [..]` (solo para el autor).
- Superadmin: tabla de destacadas (usuario, título, # stories) en la sección de stories. Admin puede borrar una destacada (admin_actions `delete_highlight`).

Clientes (iOS):
- Perfil: fila de círculos bajo los datos ("Destacadas"). Tu propio perfil muestra un "+ Nueva".
- Crear: desde "+ Nueva" (elige stories del Archivo y vivas en cuadrícula → nombre → portada) y desde el visor de tu story / Archivo: "Destacar" → elegir destacada o crear nueva.
- Visor: el mismo de stories, sin "Visto por" para otros, sin responder.
- Editar destacada: renombrar, cambiar portada, quitar stories, borrar.

## 2. Sugerencias de gente a seguir
- `GET /v1/suggestions?limit=20&lat=&lng=` (auth) → `{ items: [{ user, reason, mutuals_count, mutuals: [user] (máx 2) }] }`.
- `reason` (en orden de peso): `"friends_of_friends"` (la siguen personas que tú sigues), `"same_places"` (calificó en lugares donde tú calificaste), `"nearby"` (calificó a ≤ 50 km de lat/lng o de tu última calificación en los últimos 60 días), `"popular"` (más seguidores / actividad reciente, de relleno). Si cae en varias, gana la de más peso.
- Excluye: tú, a quien ya sigues, bloqueos (en ambos sentidos), baneados, cuentas sin username, descartados.
- `POST /v1/suggestions/:username/dismiss` → `{ ok: true }` (tabla `suggestion_dismissals` (user_id, dismissed_user_id, created_at), único). Un descartado no vuelve a salir en 90 días.
- Rendimiento: consultas SQL directas, sin jobs; < 150 ms con datos actuales. Cachear por usuario 10 min está bien (invalidar al seguir/descartar).
- Textos de razón (clientes): "Lo siguen @ana y 3 más" · "Calificó en lugares donde tú has estado" · "Cerca de ti" · "Popular en SpotMyBrew".

Clientes (iOS y web):
- Feed "Para ti": carrusel horizontal "Sugerencias para ti" después de la 3.ª tarjeta (tarjetas con avatar, nombre, razón, botón Seguir y ✕ para descartar). Si sigues a < 3 personas, el carrusel va hasta arriba.
- Buscar personas: con la caja vacía, mostrar la lista de sugerencias.
- Perfil propio con "Siguiendo" en 0: botón "Encuentra gente para seguir" → lista completa.

## 3. Invitar amigos
- Link: `https://spotmybrew.com/i/<username>`.
- Web `/i/[username]`: página pública con avatar, nombre, sus números (calificaciones, lugares) y "@x te invita a SpotMyBrew". Botón "Descargar en el App Store" (link de la App Store; en Android/escritorio también "Usar en la web" → /entrar). OG image/meta con nombre y avatar ("@x te invita a SpotMyBrew"). Guarda la cookie `smb_ref=<username>` (30 días, httpOnly, SameSite=Lax). Usuario inexistente/baneado → 404 normal.
- Registro: `POST /v1/auth/verify` acepta `ref` (username) opcional. Solo cuenta cuando la cuenta se **crea** en esa verificación: guarda `users.invited_by_id` (FK nullify), el nuevo **sigue automáticamente** al que lo invitó y el que invitó recibe aviso kind `"invite_joined"` ("@beto se unió a SpotMyBrew con tu invitación") con push (setting `invite_joined`, prendido por defecto, en el grupo de push de "follow"). Ref inválido/baneado/bloqueado → se ignora sin error.
- `GET /v1/me` agrega `invite_url` y `invited_count` (cuántos se unieron con tu link).
- Web: en /entrar, si hay cookie `smb_ref`, mandar `ref` al verificar y mostrar "Te invitó @x". Botón "Invitar amigos" en el menú de usuario (copiar link / compartir con Web Share API).
- iOS: "Invitar amigos" en Perfil (y en el estado vacío del feed y de Siguiendo) → ShareLink con texto "Únete a SpotMyBrew, yo ahí califico mi café y mi cerveza: <link>". Muestra `invited_count`.
- **Universal links** (iOS):
  - Web sirve `/.well-known/apple-app-site-association` (JSON, `Content-Type: application/json`, sin redirect) con `applinks` para el app id `<TEAM_ID>.com.spotmybrew.app` (usar el bundle id real de `ios/project.yml` y el team id del proyecto) en paths `/i/*`, `/u/*` y la ruta pública de un check-in si existe.
  - iOS: entitlement `com.apple.developer.associated-domains` = `applinks:spotmybrew.com`. Abrir `/u/x` → perfil; `/i/x` → si no hay sesión, guarda el ref y lo manda en verify al registrarse; si hay sesión, abre el perfil de x; check-in → detalle.
  - Si el link se abre antes de instalar (App Store), no hay atribución (sin deep links diferidos): está bien.

## 4. Registro de push: 90 días
- `push_deliveries` con `created_at` > 90 días se borra. Sin infraestructura nueva: limpieza oportunista desde el envío de push (como mucho una vez por hora, con `Rails.cache` o un registro en DB), borrando en lotes. Test incluido.
- Privacidad (web): decir "se borra a los 90 días".

## 5. Privacidad y términos (web)
Actualizar `/privacidad`: Destacadas (lo que pongas en una destacada lo ven usuarios con sesión aunque ya pasaron las 24 h; quítalo cuando quieras), sugerencias (usamos a quién sigues, dónde calificas y tu ubicación aproximada para sugerirte gente; no compartimos tu ubicación), invitaciones (guardamos quién te invitó; cookie `smb_ref` 30 días), retención push 90 días. Fecha de actualización nueva.

## 6. Versiones
- iOS 1.5.0 (14). `store/app-store.md`: What's New 1.5.0 (es/en) y notas para el revisor (cómo ver Destacadas y sugerencias con la cuenta de prueba).

## Notas del API

- **Destacadas**: todo con sesión (401 sin ella). Tablas `highlights` / `highlight_items` como en §1.
  - **highlight json**: `{ id, title, cover_story_id, cover_url, stories_count, updated_at }` (extra: `cover_story_id`). `cover_url` = miniatura cuadrada 300×300 JPEG de la portada (la foto; en video, su `poster`; video sin poster → `null`). `updated_at` con milisegundos.
  - `GET /v1/users/:username/highlights` → `{ items: [highlight] }`. Orden: `position` asc. **Una destacada nueva sale primero** (como Instagram). Las destacadas **vacías solo las ve el autor** (para los demás no salen en la lista). Usuario con bloqueo en cualquier dirección, suspendido o sin username → 404.
  - `GET /v1/highlights/:id` → `{ highlight, stories: [story] }` en el orden de la destacada (vivas y archivadas, story json de siempre con `expired`). Bloqueo/suspendido/inexistente → 404. `viewed` siempre `false` ahí; **los clientes no deben llamar `POST /v1/stories/:id/view` ni `reply` desde una destacada** (en archivadas el API ya da 404). `views_count` y `highlight_ids` solo salen si eres el autor.
  - `POST /v1/highlights { title, story_ids, cover_story_id? }` → 201 highlight. `title` se limpia (espacios) y es obligatorio, ≤ 30. **Pide al menos una story** (422 "Elige al menos una story"). Ids repetidos se ignoran. Stories que no son tuyas → 422 "Solo puedes destacar tus propias stories". `cover_story_id` tiene que estar entre `story_ids` (422); sin él, la portada es la primera. Límites → 422: "Puedes tener hasta 50 destacadas", "Una destacada puede tener hasta 100 stories".
  - `PATCH /v1/highlights/:id` → highlight. `story_ids` (orden completo) **reemplaza** todo y entonces se ignoran `add_story_ids`/`remove_story_ids`; si no, primero `remove_story_ids` y luego `add_story_ids` (se agregan al final; las que ya estaban se ignoran). `cover_story_id: null` = la primera. Si la portada sale de la destacada, pasa a la primera que quede (o `null` si queda vacía; la destacada vacía se queda). De otra persona → 403 "Esa destacada no es tuya"; no visible → 404.
  - `PATCH /v1/me/highlights/order { ids }` → `{ ok: true }`. Los `ids` quedan en ese orden y las que no mandes van después en su orden anterior. Un id que no es tuyo → 422.
  - `DELETE /v1/highlights/:id` → 204 (autor, o admin con bitácora `delete_highlight`); otro → 403. No borra las stories. También `DELETE /v1/admin/highlights/:id` (solo admins) → 204.
  - Story json del autor agrega `highlight_ids: [..]` (ordenados) en todos lados (rail, `GET /v1/stories/:id`, Archivo, `GET /v1/users/:u/stories`, destacada).
  - Borrar una story la saca de sus destacadas (portada → la primera que quede). Borrar la cuenta borra sus destacadas.
  - Superadmin: `GET /v1/superadmin/highlights` (`q` busca por título o usuario) → items `{ id, user: {id, username, display_name, email}, title, stories_count, cover_story_id, position, created_at, updated_at }`. Sin sort extra (solo newest/oldest). Botón borrar → `DELETE /v1/admin/highlights/:id`.
- **Sugerencias**: `GET /v1/suggestions?limit=20&lat=&lng=` (sesión; `limit` 1–50, default 20; rate limit 60/min) → `{ items: [{ user, reason, mutuals_count, mutuals }] }`.
  - `user` = el user json completo (como en búsqueda: conteos, `following: false`, `follows_you`, `blocked`). `mutuals` = hasta 2 user cortos `{ id, username, display_name, avatar_url }` (gente que tú sigues y que lo sigue; sin bloqueados/suspendidos). `mutuals_count` = total de esos; **solo es > 0 en `friends_of_friends`** (si no, `0` y `[]`). Texto sugerido: "Lo siguen @<mutuals[0]> y <mutuals_count − 1> más".
  - Orden: todos los `friends_of_friends` (más mutuals primero), luego `same_places` (más lugares en común), `nearby`, `popular`. Cada persona sale una vez con la razón de más peso.
  - `nearby`: calificó en los últimos 60 días en un lugar a ≤ 50 km de `lat/lng`; sin `lat/lng`, del lugar de **tu** última calificación (de cualquier fecha). Sin ninguno de los dos no hay `nearby`.
  - `popular`: relleno por seguidores + calificaciones de los últimos 30 días (puede incluir cuentas sin calificaciones si no hay más).
  - Excluye a ti, a quien sigues, bloqueos en ambos sentidos, suspendidos, cuentas sin username y descartados (90 días).
  - Caché 10 min por usuario/zona (lat/lng redondeados a 0.1°) **pero se vuelve a filtrar en cada request**: seguir, descartar o bloquear saca a la persona al instante, sin esperar la caché. Al seguir desde el carrusel, los clientes pueden quitar la tarjeta localmente.
  - `POST /v1/suggestions/:username/dismiss` → `{ ok: true }` (idempotente; repetir reinicia los 90 días; username inexistente → 404; tu propio username → ok sin hacer nada).
- **Invitaciones**:
  - `POST /v1/auth/verify { email, code, ref? }`: `ref` = username (acepta `@`, mayúsculas y espacios). Solo cuenta si la cuenta **se crea** en esa verificación; inválido, suspendido o sin username → se ignora sin error. Se guarda `users.invited_by_id`.
  - **Desviación**: el seguir automático y el aviso `invite_joined` se hacen **cuando el nuevo elige su username por primera vez** (`PATCH /v1/me { username }`), no en el verify: en el verify todavía no tiene username y el aviso diría "@ se unió…". Si para entonces hay bloqueo entre los dos (o quien invitó está suspendido), no se sigue ni se avisa. Quien invitó recibe **solo** `invite_joined` (no además un `follow`). Cambiar el username después no vuelve a avisar.
  - Aviso `kind: "invite_joined"`, `actor` = el nuevo, `subject: null`. Push: "@beto se unió a SpotMyBrew con tu invitación" / "@beto joined SpotMyBrew with your invite"; `data.target = { type: "user", id, username }`. Setting `push.invite_joined` (default `true`) en `GET/PATCH /v1/me/settings` (los clientes lo muestran en el grupo de "follow"). Las apps 1.4.0 ignoran el kind (ya descartaban kinds desconocidos).
  - `GET /v1/me` (y la respuesta de verify/PATCH me) agrega `invite_url` (`"https://spotmybrew.com/i/<username>"`, `null` sin username) e `invited_count` (cuentas creadas con tu link que ya eligieron username, sin suspendidas).
- **Push 90 días**: al registrar cada envío en `push_deliveries` se intenta la limpieza: como mucho una vez por hora por proceso (`Rails.cache`), borra filas con `created_at` de hace más de 90 días en lotes de 1000 (hasta 20 lotes por pasada). Nunca rompe el envío.
- Migraciones: `20261207000001_create_highlights`, `…02_create_suggestion_dismissals`, `…03_add_invited_by_to_users` (aditivas; corre `db:prepare` en el PRE_DEPLOY).
