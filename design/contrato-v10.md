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
