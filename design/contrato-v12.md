# SpotMyBrew — contrato v12 (editar, varias fotos, borrar avisos, foto de perfil grande, traducir)

JSON snake_case, textos es/en. Solo se agrega: las apps viejas siguen funcionando con `photo` y `photo_url`.

## 0. Pedido del dueño (2026-12-29)
Editar comentarios, lugares y demás; borrar notificaciones; más de una foto; ver grande la foto de perfil; traducir comentarios.

## 1. API
- `PATCH /v1/comments/:id` `{body}` → el comentario. Solo su autor (403). Las menciones nuevas avisan; las que ya estaban no.
  - `comment` JSON agrega `edited_at` (null si no se ha editado) y `can_edit`.
- `PATCH /v1/checkins/:id` `{rating?, drink?, note?, photos?}` → `{checkin}`. Solo su autor. El lugar no cambia. `drink` y `note` vacíos se borran.
  - `photos` es la lista completa en orden, con la portada primero: `id` de las que se quedan y signed_id de las nuevas. Sin la llave, no se tocan. Máximo 6.
- `POST /v1/checkins` acepta `photos: [signed_id]` (máximo 6). `photo` sigue sirviendo; si llegan las dos, gana `photos`.
  - `checkin` JSON agrega `photos: [{id, url}]` (el `id` es texto) y `edited_at`. `photo_url` es la portada.
- `DELETE /v1/notifications/:id` y `DELETE /v1/notifications?up_to=<id>` → `{unread_count}`. Los avisos que lleguen después de `up_to` se quedan.
- `user` JSON agrega `avatar_full_url` (hasta 1200 px).
- Lugares: `can_edit` también para quien lo dio de alta **a mano** mientras no tenga dueño. Los que vienen de Google Maps no: ahí solo el dueño o un admin.
  - Por eso `can_edit` ya no significa "es tu lugar": "¿Es tu lugar? Reclámalo" depende de `claimed`/`owner`, no de `can_edit`.

## 2. Clientes (iOS y Android)
- Comentario tuyo: "Editar" en su menú; se corrige en la misma caja. Dice "· editado".
- Calificación tuya: "Editar" en "⋯" abre estrellas, fotos, bebida y nota.
- Fotos al calificar: hasta 6, varias a la vez desde la galería, "Hacer portada" y "Quitar". En la tarjeta se deslizan ("1/3") y todas salen en FOTOS del lugar.
- Avisos: deslizar borra uno; "Borrar todos" (con confirmación) va arriba de la lista. "Marcar todo como leído" sigue donde estaba.
- Foto de perfil: tocar la de otra persona la abre a pantalla completa. Tocar la tuya sigue abriendo "Editar perfil"; dejarla presionada la abre en grande.
- "Traducir" en comentarios y notas de otros cuando el idioma detectado no es el de la app. En el teléfono, sin mandar el texto al API: iOS 18 lo cambia ahí mismo, iOS 17.4 abre la hoja del sistema (antes no sale); Android usa ML Kit y la primera vez descarga el idioma.
- iOS: `topInsetGuard()` baja el encabezado del editor de fotos cuando el sistema lo presenta sin área segura (el "Listo" quedaba bajo el notch al elegir del carrete).

La web recibe los mismos campos pero todavía muestra solo la portada y no edita.
