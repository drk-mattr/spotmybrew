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
