# SpotMyBrew — contrato v7 (filtros, chat, compartir posts, stories)

JSON snake_case, errores como hoy, textos traducibles (es/en) en las tres capas (API `config/locales`, iOS String Catalog, web `messages/*.json`).
Las apps viejas deben seguir funcionando: solo se agrega.

## 0. Decisiones del dueño (2026-12-05)
- **1.3.0** (iOS build 12) = lo que ya está + **filtros de foto**. Se manda a revisión sola.
- **1.4.0** (iOS build 13+) = chat (1 a 1 **y grupos**), compartir posts por chat, **stories** (foto y **video corto**).
- Cualquiera le puede escribir a cualquiera. Lo de desconocidos cae en la pestaña **"Desconocidos"**; si contestas, la conversación se mueve a la bandeja normal.
- Stories: **solo desde el móvil** (ni ver ni subir en web). Duran **24 h**. Solo usuarios con sesión las ven. El autor ve **quién la vio y a qué hora**.
- Chat: en iOS y web. Android en pausa.
- Sin servicios externos: Postgres + R2 + Action Cable (Rails 8, Solid Cable sobre Postgres) + push APNs ya existente.

## 1. Filtros de foto (1.3.0, solo clientes)
Al elegir/tomar foto para calificar (y después para stories): tira horizontal de filtros con vista previa en miniatura + "Ajustes" (brillo, contraste, calidez, saturación; sliders). El archivo que se sube ya va con el filtro aplicado (JPEG). El API no cambia.
Filtros (nombre igual en todos los idiomas): Original · Espresso (cálido, contraste alto) · Latte (cremoso, suave, desaturado leve) · Cold Brew (frío, azulado) · Lager (dorado, brillante) · Stout (B/N con contraste) · Hazy (desvanecido, sombras levantadas) · Roast (sepia profundo). Definirlos una sola vez por plataforma como datos (no lógica regada).
iOS: Core Image (CIFilter / CIColorMatrix / CIPhotoEffect*), render en GPU, preview en vivo rápido. Web: canvas 2D con `ctx.filter` o matrices de color; aplicar al exportar.

## 2. Chat (1.4.0)
### Modelo
- `conversations` (kind direct|group, title ≤ 60 (grupo), avatar (grupo, Active Storage), created_by_id, last_message_at).
- `conversation_members` (conversation_id, user_id, role admin|member, folder inbox|strangers, last_read_message_id, muted_until, joined_at, left_at). Único (conversation, user).
- `messages` (conversation_id, user_id, kind text|photo|video|checkin|story_reply|system, body ≤ 2000, photo/video (Active Storage, mismas reglas que fotos; video ≤ 50 MB, ≤ 60 s), checkin_id, story_id, created_at, deleted_at (soft)).
- Direct: a lo más una conversación por par de usuarios.
- Grupo: 3..50 miembros; quien crea es admin; admins agregan/quitan y renombran; cualquiera puede salirse. Mensajes `system` ("@ana agregó a @beto", "@beto salió").
### Desconocidos
- Al crear un direct o agregarte a un grupo: tu `folder` = `inbox` si tú sigues a quien te escribe/agrega (o ya habías escrito en esa conversación), si no `strangers`.
- Cuando mandas tu primer mensaje en una conversación que tienes en `strangers` → pasa a `inbox`.
- Push de mensajes de desconocidos: solo uno por conversación hasta que contestes ("@ana te mandó un mensaje"), sin el texto.
### Endpoints (auth)
- `GET /v1/conversations?folder=inbox|strangers&cursor=` → `{ items: [conversation], next_cursor }` ordenado por last_message_at desc. conversation: `{ id, kind, title, avatar_url, members: [user] (máx 5 + members_count), last_message: message|null, unread_count, folder, muted, role }`. En direct, `title`/`avatar_url` = el otro usuario.
- `GET /v1/conversations/unread_count` → `{ inbox, strangers }` (conversaciones con no leídos). `GET /v1/me` agrega `unread_messages` (inbox).
- `POST /v1/conversations { user_ids: [..], title? }` → 1 id = direct (find-or-create), 2+ = grupo nuevo. 422 si hay bloqueo con alguno, si alguno está baneado o si pasas 50.
- `GET /v1/conversations/:id`, `PATCH /v1/conversations/:id { title, avatar (signed_id), muted (bool), folder: "inbox" }`.
- `POST /v1/conversations/:id/members { user_ids }`, `DELETE /v1/conversations/:id/members/:username` (admin quita / tú te sales).
- `GET /v1/conversations/:id/messages?before=<id>` → `{ items: [message] (nuevos primero), next_before }`, 40 por página.
- `POST /v1/conversations/:id/messages { body } | { photo: signed_id } | { video: signed_id, poster: signed_id } | { checkin_id }` → 201 message. rate_limit 60/min por usuario.
- `DELETE /v1/messages/:id` (tuyo) → borra contenido, queda "Mensaje eliminado".
- `POST /v1/conversations/:id/read { message_id }`.
- `POST /v1/checkins/:id/share { user_ids: [], conversation_ids: [], body? }` → manda un mensaje `checkin` a cada uno (direct find-or-create por usuario) → `{ conversation_ids }`.
- message: `{ id, conversation_id, kind, body, photo_url, video_url, poster_url, checkin (checkin json | null si ya no existe), story (resumen | null si expiró), user, created_at, deleted }`.
- Reportes: `POST /v1/reports` acepta `target_type: "message" | "story"`. Bloquear a alguien: ya no puede escribirte en direct; en grupos sus mensajes se te ocultan.
### Tiempo real
- Action Cable en `/cable` (`wss://api.spotmybrew.com/cable`), auth con el mismo token Bearer (query `?token=` o header). Adapter Solid Cable (Postgres, sin Redis). Verificar que el Worker proxy `infra/api-proxy` deja pasar el upgrade a WebSocket; si no, arreglarlo.
- `UserChannel` (uno por usuario) emite: `{ type: "message", message, conversation }`, `{ type: "read", conversation_id, user_id, message_id }`, `{ type: "conversation", conversation }` (nueva/cambió), `{ type: "typing", conversation_id, user }` (el cliente manda `typing` por el canal; opcional).
- Push kind `message` (setting `push.message`, default true): título = nombre del grupo o del usuario, cuerpo = "@ana: texto…" (o "📷 Foto", "🎬 Video", "Compartió una calificación"); no se manda si la conversación está silenciada o si el usuario está conectado al canal y viendo esa conversación (best effort). target `{ type: "conversation", id }`.
### Privacidad
- Superadmin/admin **no leen** el contenido de mensajes: en superadmin solo métricas (conversaciones, mensajes por día, grupos) y conteos. Solo los mensajes **reportados** muestran su contenido a admins en Reportes.
- Borrar cuenta: sus mensajes quedan como "Usuario eliminado · Mensaje eliminado".

## 3. Stories (1.4.0, solo móvil)
- `stories` (user_id, media_type photo|video, media (Active Storage), poster (video), duration_ms (video ≤ 30 000), caption ≤ 200, cafe_id?, drink ≤ 60?, expires_at = created_at + 24h, views_count).
- `story_views` (story_id, user_id, viewed_at), único por (story, user). El autor no cuenta como vista.
- Sin sesión → 401 en todo `/v1/stories*`. Bloqueados/baneados excluidos.
- `GET /v1/stories?lat=&lng=` → rail: `{ items: [{ user, stories: [story], has_unseen }] }` — primero tú (si tienes), luego gente que sigues con stories vivas (no vistas primero), luego gente a ≤ 50 km (stories con cafe cerca o autor con check-ins cerca), máx 50 usuarios.
- `GET /v1/users/:username/stories` → stories vivas de esa persona.
- `POST /v1/stories { media: signed_id, media_type, poster?: signed_id, duration_ms?, caption?, cafe_id?, drink? }` → 201. Fotos ≤ 10 MB; video mp4/mov H.264 ≤ 50 MB y ≤ 30 s (el cliente lo comprime a 720p antes de subir).
- `DELETE /v1/stories/:id` (autor o admin).
- `POST /v1/stories/:id/view` (idempotente; registra viewed_at la primera vez).
- `GET /v1/stories/:id/viewers?before=` (solo autor) → `{ items: [{ user, viewed_at }], next_before, views_count }`.
- `POST /v1/stories/:id/reply { body }` → manda DM (message kind `story_reply` con la story) al autor.
- story json: `{ id, user, media_type, media_url, poster_url, duration_ms, caption, cafe: {id,name,kind}|null, drink, created_at, expires_at, viewed (por mí), views_count (solo autor) }`.
- Expiración: nada expirado se devuelve nunca. Un job (ActiveJob; buscar la forma más simple confiable en DO App Platform — p. ej. purga perezosa al crear/leer + job recurrente si hay infraestructura; NO cambiar el app spec de DO sin decírmelo) borra media de R2 y filas de stories expiradas > 24 h (dejar story_views 7 días para métricas o borrarlas con la story; documentar).
- Push: ninguno por stories nuevas. Respuesta a story = push `message`.
- Superadmin: tabla stories (metadatos, sin media de stories ajenas salvo reportadas) y métricas (stories/día, vistas).

## 4. Clientes 1.4.0
### iOS
- **Mensajes**: ícono de avión de papel en el header de Inicio con badge (unread inbox). Bandeja con pestañas **Mensajes · Desconocidos** (badge cada una). Nueva conversación (buscar personas, una = direct, varias = grupo con nombre). Pantalla de chat: burbujas, fecha/hora, "Visto" en direct (por last_read), escribiendo…, enviar texto, foto (cámara/fototeca con filtros), video corto, mantener presionado → copiar/borrar/reportar. Info del chat: miembros, renombrar, foto del grupo, agregar/quitar (admin), silenciar, salir, bloquear/reportar (direct). Reconexión del WebSocket y respaldo con polling si falla. Tocar push → abre la conversación.
- **Compartir post**: en el ⋯ / botón de compartir de cada calificación → hoja "Enviar a" (recientes + buscar, multi-selección, mensaje opcional) + "Compartir fuera" (ShareLink con la URL pública). En el chat la tarjeta del post abre la calificación.
- **Stories**: rail de círculos arriba del feed (anillo naranja = no vista). Crear: botón "+" en tu círculo → cámara (foto; mantener para video ≤ 30 s) o galería, filtros, texto, etiqueta de lugar/bebida, publicar. Visor a pantalla completa: barras de progreso, tap derecha/izquierda, mantener = pausa, deslizar abajo = cerrar, responder (DM), ⋯ reportar/borrar. Tus stories: "Visto por N" → lista con hora. Marca `view` al mostrarse.
- Permisos: cámara, micrófono (video), fototeca. Textos en InfoPlist.xcstrings.
### Web
- **Mensajes** (`/mensajes`): ícono en el header con badge, layout de escritorio de dos columnas (lista con pestañas Mensajes/Desconocidos + chat), grupos, fotos (con filtros) y posts compartidos, WebSocket (Action Cable JS client o WebSocket nativo con el protocolo de Action Cable), "Visto", borrar/reportar. Compartir post desde la web. **Sin stories en web** (si un mensaje es respuesta a story, mostrar "Respondió a tu story" con miniatura si sigue viva).
### Notificaciones / Configuración
- Configuración → Notificaciones agrega "Mensajes". Notificaciones in-app no incluyen mensajes (van al badge de Mensajes).
### Apple
- Age rating: Messaging and Chat = Yes. Notas del revisor: cómo probar chat y stories con la cuenta de revisión. Privacidad (`/privacidad`): agregar mensajes, stories (24 h), quién vio tus stories.
