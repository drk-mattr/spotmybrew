# SpotMyBrew — contrato v5 (foto de perfil, admin, reclamar lugar)

JSON snake_case. `user` = forma actual de ApiJson.user. Errores como hoy: `{ error }` con 401/403/404/422.
Versión de las apps para este lote: **1.2.0** (iOS build 6, Android versionCode 4).

## 1. Foto de perfil
Ya existe en el API: `POST /v1/uploads` (firma directa a R2) → PUT del archivo → `PATCH /v1/me { avatar: <signed_id> }`.
Nuevo: `PATCH /v1/me { avatar: null }` (o `remove_avatar: true`) quita la foto.
- `avatar_url` sale en `user` (variant cuadrada 400×400 jpeg; agregar variant `:thumb` si no existe).
- Mismas reglas que fotos de check-in: JPG/PNG/WEBP/HEIC ≤ 10 MB. Si R2 no está disponible, `503 uploads_unavailable`.
Clientes: en "Editar perfil", tocar el avatar → Cámara / Fototeca (o archivo en web) / Quitar foto. Recorte cuadrado en el cliente si es fácil; si no, el server recorta (resize_to_fill).

## 2. Admin
- `users.admin` boolean (default false). Se vuelve admin al iniciar sesión o en `GET /v1/me` si su email está en `ENV["ADMIN_EMAILS"]` (lista por comas, sin distinguir mayúsculas). Sacarlo de la lista NO quita el admin automáticamente (se quita desde el panel o consola).
- `GET /v1/me` agrega `admin: true|false`. Nunca se expone `admin` en users públicos.
- `users.banned_at` (datetime). Usuario baneado: no puede iniciar sesión (`403 { error: "Tu cuenta fue suspendida" }`), sus sesiones se borran, su contenido (check-ins, perfil) desaparece de feeds/búsquedas/lugares (como un bloqueo global) y sus stats se recalculan.
- Toda acción de admin se guarda en `admin_actions` (admin_id, action, target_type, target_id, details jsonb, created_at).

Endpoints (todos auth + admin; si no es admin → 403 `{ error: "Solo administradores" }`):
- `GET  /v1/admin/summary` → `{ open_reports, pending_claims, users, cafes, checkins, checkins_today }`
- `GET  /v1/admin/reports?status=open|reviewed&before=<id>` → `{ items, next_before }`, 30 por página, recientes primero.
  item: `{ id, reason, details, created_at, reviewed_at, reporter: user, reports_count (cuántos reportes tiene ese mismo target), target_type: "checkin"|"user", target: <checkin json | user json + email> | null (si ya no existe) }`
- `POST /v1/admin/reports/:id/review { action: "dismiss" | "remove" | "ban" }` → marca reviewed_at en TODOS los reportes abiertos del mismo target. `remove` borra el check-in (si target es user: equivale a ban). `ban` banea al autor. → `{ ok: true }`
- `DELETE /v1/admin/checkins/:id` → 204 (borra foto, likes, notificaciones; recalcula stats).
- `DELETE /v1/admin/cafes/:id` → 204 (borra el lugar con sus check-ins, bebidas, favoritos; recalcula stats de usuarios).
- `PATCH  /v1/admin/cafes/:id { name, address, kind, lat, lng }` → cafe json.
- `GET  /v1/admin/users?q=&before=` → `{ items: [user + email, admin, banned_at, created_at], next_before }` (q busca username/display_name/email).
- `POST /v1/admin/users/:username/ban` / `DELETE /v1/admin/users/:username/ban` → `{ ok: true }`. No puedes banearte a ti ni a otro admin.
- `DELETE /v1/admin/users/:username` → 204 (borra la cuenta igual que "Eliminar mi cuenta").
- `GET  /v1/admin/claims?status=pending|approved|rejected&before=` → `{ items: [claim], next_before }`
- `POST /v1/admin/claims/:id/approve` / `POST /v1/admin/claims/:id/reject { reason? }` → claim json.
- Además: `DELETE /v1/checkins/:id` existente acepta también a un admin (no solo al autor).

## 3. Reclamar un lugar (dueños)
- Tabla `cafe_claims` (cafe_id, user_id, status pending|approved|rejected, role (dueño|gerente|empleado, string ≤ 30), contact_phone ≤ 30, message ≤ 500, reviewed_by_id, reviewed_at, reject_reason). Un claim pending por (user, cafe); un lugar tiene a lo más un dueño aprobado (`cafes.owner_id`, FK nullify).
- `POST /v1/cafes/:id/claim { role, contact_phone, message }` (auth) → 201 claim. 422 si el lugar ya tiene dueño o ya tienes uno pendiente. Avisa por correo a REPORTS_EMAIL si existe.
- `cafe` JSON agrega: `claimed: bool`, `owner: user|null`, y con sesión `my_claim: "pending"|"approved"|"rejected"|null`, `can_edit: bool` (dueño o admin).
- Dueño aprobado puede: `PATCH /v1/cafes/:id { name, address, description (≤ 300), website, instagram, phone }` → cafe json (agregar columnas description, website, instagram, phone a cafes; salen en cafe JSON). El dueño NO puede borrar calificaciones (puede reportarlas como cualquiera).
- Al aprobar/rechazar: notificación kind `"claim"` al que reclamó: subject = `{ type: "cafe", id, name, kind, status }`. Copy: "Ya eres dueño de {lugar} en SpotMyBrew" / "No pudimos confirmar que {lugar} es tuyo".
- Badge "Dueño" junto al nombre del usuario dueño cuando califica su lugar o en la ficha ("Lugar verificado · administrado por @x").
- claim json: `{ id, status, role, contact_phone, message, created_at, reviewed_at, reject_reason, cafe: {id, name, kind, address, city_name}, user: user + email (solo para admin) }`

## Clientes (iOS, Android, Web)
- Editar perfil: cambiar/quitar foto de perfil.
- Ficha del lugar: botón discreto "¿Es tu lugar? Reclámalo" (si no tiene dueño y no tienes claim) → formulario (rol, teléfono, mensaje) → "Recibimos tu solicitud. Te avisamos cuando la revisemos." Si `my_claim == "pending"`: "Solicitud en revisión". Si `can_edit`: botón "Editar lugar". Mostrar description/website/instagram/phone si existen.
- Si `me.admin`: entrada "Admin" (en Perfil en móvil; en el menú del usuario en web, ruta /admin) con:
  - Resumen (números) · Reportes (abiertos/revisados, con acciones Descartar / Borrar contenido / Banear) · Reclamos (Aprobar / Rechazar) · Usuarios (buscar, banear/desbanear, borrar) · Lugares (buscar con /v1/places/search, editar, borrar).
  - En cualquier check-in, menú "⋯" agrega "Borrar (admin)"; en perfiles, "Banear (admin)"; en ficha de lugar, "Editar"/"Borrar lugar (admin)". Toda acción destructiva con confirmación.
- Si no eres admin no cambia nada visible.
- Notificaciones: soportar kind "claim"; ignorar kinds desconocidos.

## Notas del API

- **Foto de perfil (§1)**: `PATCH /v1/me` con `avatar: null`/`""` o `remove_avatar: true` quita la foto (si en el mismo PATCH viene un `avatar` nuevo, gana el nuevo). Mandar otros campos sin la llave `avatar` no la toca. La variant `:thumb` ahora es 400×400 `resize_to_fill` en JPEG (`avatar_url` en todo `user`).
- **Admin (§2)**: sin sesión → 401; con sesión sin admin → 403 `{ error: "Solo administradores" }`. `admin` sale solo en `GET /v1/me` (y en `user` de `POST /v1/auth/verify`, que es la misma forma). La promoción por `ADMIN_EMAILS` se hace al verificar el código y en `GET /v1/me`.
- **Baneo**: `banned_at` oculta al usuario de feeds, ficha del lugar (check-ins), búsqueda de personas, seguidores/siguiendo, likes y avisos (de cualquiera, con o sin sesión). `GET /v1/users/:username` (y sus check-ins/seguidores) de un baneado → 404, salvo para admins. Sus check-ins no se borran (al desbanear vuelven) pero dejan de contar en promedios, score, bebidas y la foto del lugar; se recalculan al banear y al desbanear. Los follows no se cortan: los contadores `followers_count`/`following_count` de otros todavía los cuentan. Sus sesiones se borran; si un token viejo llega, 401. Banear/borrar a uno mismo o a otro admin → 422 `{ error }`.
- **Reportes**: `POST …/review` lee `action` del cuerpo JSON (o del query string). `remove`/`ban` sobre un target que ya no existe solo marca revisado. `reports_count` = todos los reportes del target (abiertos y revisados). **Cambio**: borrar un check-in ya NO borra sus reportes (quedan con `target: null`, para el historial); borrar una cuenta sí borra los reportes contra ella (como antes).
- **Lugares**: `PATCH /v1/admin/cafes/:id` también acepta description/website/instagram/phone; si cambia `kind` se recalcula el score. `DELETE` borra también sus reclamos. `GET /v1/admin/users` pagina por id de usuario (30), más nuevos primero; `q` busca username/nombre (sin acentos, "@" opcional) o email (contiene).
- **admin_actions.action**: `delete_checkin`, `delete_cafe`, `update_cafe`, `delete_user`, `ban_user`, `unban_user`, `review_report` (details.review), `approve_claim`, `reject_claim`. También se anota cuando un admin borra un check-in ajeno con `DELETE /v1/checkins/:id` o edita con `PATCH /v1/cafes/:id` sin ser el dueño.
- **Reclamos (§3)**: `role` debe ser `dueño|gerente|empleado` (se normaliza a minúsculas); `contact_phone` y `message` opcionales. Rate limit 10/h por usuario. Tras un rechazo se puede volver a reclamar. Al aprobar, los demás reclamos pendientes del mismo lugar se rechazan solos (reason "Otra persona ya administra este lugar", con su aviso). Aprobar/rechazar un claim ya revisado → 422. El aviso `claim` tiene como `actor` al admin que lo revisó. `claimed`, `owner` (null si el dueño está baneado), `description`, `website`, `instagram`, `phone` van en `ApiJson.cafe` (ficha, top, favoritos, búsqueda), no en `map_cafe`; `my_claim` (status del reclamo más reciente) y `can_edit` solo con sesión. `PATCH /v1/cafes/:id` sin ser dueño/admin → 403 `{ error: "Solo el dueño puede editar este lugar" }`; límites: description 300, website 200, instagram 60, phone 30 (vacío → null).
- **Extra — badge "Dueño"**: cada check-in trae `by_owner: true|false` (el autor es el dueño del lugar), para pintar el badge en feeds sin pedir la ficha.
