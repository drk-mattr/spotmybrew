# SpotMyBrew — contrato v11 (menciones con @ a personas y lugares)

JSON snake_case, textos es/en. Solo se agrega: apps viejas ignoran `mentions`, `handle` y el kind `mention`.

## 0. Decisiones del dueño (2026-12-15)
- Se puede etiquetar con @ a **personas y lugares** en comentarios, nota de la calificación y mensajes.
- Cada lugar recibe un **@handle automático** con su nombre al crearse ("Cafe Imelda" → `@cafe-imelda`); si ya existe, consecutivo (`@cafe-imelda-2`, `-3`…). Se fija al crear y no cambia. Los lugares existentes recibieron handle por antigüedad (el más viejo sin número).
- Personas y lugares comparten **un solo espacio de nombres**: un lugar no toma el @ de una persona ni al revés (username → "no está disponible").
- En **API + iOS + Android + web** a la vez.

## 1. API
- `cafes.handle` (a-z0-9, `_` y `-`, máx 50) en todo cafe JSON (`cafe`, `place`, `checkin.cafe`, subject de avisos).
- Un @ se reconoce con `(?<![\p{Alnum}_@.-])@([a-z0-9](?:[a-z0-9_-]*[a-z0-9_])?)` (sin mayúsculas; correos no cuentan; un guion final no es parte). Máx 10 por texto.
- `comment`, `checkin` y `message` JSON traen `mentions: [...]` (vacío si no hay):
  - persona: `{ handle, type: "user", username, display_name }` → link `/u/<username>` (username **actual**, aunque haya cambiado).
  - lugar: `{ handle, type: "cafe", id, slug, name, kind }` → link `/cafeterias/<slug>` (`id` solo para abrir la pantalla en las apps).
  - `handle` es como se escribió (sin @, minúsculas): el cliente pinta como link cada `@handle` del texto que esté en `mentions` (comparando sin mayúsculas); los demás `@algo` quedan como texto.
  - No se resuelven personas con bloqueo de por medio con el autor ni suspendidas.
- `GET /v1/mentions/suggestions?q=caf` (con sesión) → `{ items: [...] }`, hasta 5 personas (las que sigues primero) y luego hasta 5 lugares:
  - `{ type: "user", handle, username, display_name, avatar_url }`
  - `{ type: "cafe", handle, slug, name, kind, city_name }`
  - `q` vacío o solo "@" → `items: []`.
- Aviso kind **`mention`** (push setting `mention`, prendido por defecto):
  - A la persona mencionada en un comentario o en la nota de una calificación; si mencionan un lugar reclamado, al dueño. Uno por texto y destinatario.
  - No si no puede ver la calificación (privada que no sigue), si hay bloqueo, ni al autor de la calificación por un comentario (ya recibe `comment`).
  - En **mensajes** no hay aviso extra (ya llega el del mensaje).
  - `subject` = el de `comment` (calificación + `comment: { id, body }`) o el de la calificación con `note`. Si el aviso es por un lugar tuyo, además `mentioned_place: { slug, handle, name }`.
  - Push: "@ana te mencionó: “…”" / "@ana mencionó a Cafe Imelda: “…”".

## 2. Clientes (iOS, Android, web)
- Pintar `@handle` como link en comentarios, nota de la calificación (feed, ficha, detalle) y burbujas de chat.
- Autocompletado al escribir `@` en el campo de comentario, nota al calificar y chat: lista arriba del teclado con avatar/nombre (personas) o ícono del tipo + ciudad (lugares); al elegir, se reemplaza el `@texto` por `@handle ` (con espacio).
- Notificaciones: kind `mention` → "te mencionó en un comentario en {lugar}" / "te mencionó en su calificación de {lugar}" (o "mencionó a {mentioned_place.name}…"), con el texto como vista previa; abre la calificación (comentario: con comentarios abiertos).
- Configuración → Notificaciones: interruptor "Menciones".
- Perfil del lugar: mostrar `@handle` bajo el nombre.
