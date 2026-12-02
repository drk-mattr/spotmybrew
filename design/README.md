# Diseño de SpotMyBrew — V2 "Night Roast"

Esta es la referencia visual que deben seguir la web (`web/`), iOS (`ios/`) y Android (`android/`).
Los mockups de `v2-night-roast/` son HTML de un editor de diseño: el markup y los estilos inline son la especificación (colores, tamaños, espaciados, textos). No se ven igual abiertos directo en el navegador porque usan etiquetas del editor (`<x-dc>`, `<sc-for>`); léelos como spec.

## Las 8 pantallas

| # | Mockup | Web | iOS | Android | Qué es |
| --- | --- | --- | --- | --- | --- |
| 1 | `1-entrar.html` | `/entrar` | `LoginView` | `LoginScreen` | Email → código de 6 dígitos → @usuario la primera vez. Hero con latte art arriba a la derecha. |
| 2 | `2-inicio.html` | `/inicio` | `FeedView` | `FeedScreen` | "Hola, Rafa / ¿Qué café hoy?", toggle Amigos/Tijuana, tarjetas grandes con foto y badge naranja de calificación. |
| 3 | `3-donde.html` | `/calificar` | `WhereView` | `WhereScreen` | Paso 1 de 2. Buscador, mini mapa ilustrado, la cafetería más cercana como tarjeta naranja, lista y "¿No está? Agrégala". |
| 4 | `4-estrellas.html` | `/calificar/estrellas` | `RateView` | `RateScreen` | Paso 2 de 2. Número gigante amarillo (96 px) + palabra (Nel, Meh, Está bien, Muy bueno, ¡Brutal!), 5 estrellas en cuadros, chips de bebida, botones Foto y Nota, "Publicar calificación". |
| 5 | `5-listo.html` | `/calificar/listo` | `DoneView` | `DoneScreen` | Pantalla completa naranja, "¡Listo!" enorme, sello "#12 cafeterías", tarjeta oscura con el promedio. |
| 6 | `6-cafeteria.html` | `/cafeterias/[id]` | `CafeView` | `CafeScreen` | Foto hero de 300 px, chip "#2 EN TIJUANA", 4.6 grande, "Calificar aquí" + "Ir", "Lo que dice la gente". |
| 7 | `7-explorar.html` | `/explorar` | `ExploreView` | `ExploreScreen` | "Lo mejor de TJ", toggle Top Tijuana/Cerca de ti, el #1 como tarjeta con foto, el resto en filas numeradas. |
| 8 | `8-perfil.html` | `/perfil`, `/u/[username]` | `ProfileView` | `ProfileScreen` | Avatar naranja, "9 cafeterías descubiertas" grande, check-ins/siguiendo/seguidores, historial. |

Flujo feliz: Calificar → tocar la cafetería → tocar las estrellas → Publicar. Son 4 taps.

## Tokens

| Token | Valor | Uso |
| --- | --- | --- |
| Fondo | `#120E0B` | Fondo de todas las pantallas |
| Tarjeta | `#1E1814` | Tarjetas, filas, barra de navegación, inputs |
| Foto placeholder | `#2B1C12` | Mientras no hay foto |
| Línea | `#3A2F27` | Bordes de inputs y barra |
| Texto | `#F6EBDD` | Texto principal |
| Texto secundario | `#B5A595` | Metadatos, etiquetas |
| Acento | `#FF6A2B` | Botón principal, tab activa, tarjeta destacada |
| Texto sobre acento | `#120E0B` | Siempre oscuro sobre naranja |
| Estrellas | `#FFC53D` | Calificaciones y números de rating |
| Estrella apagada | `#4A3D33` | |

- Títulos: **Bricolage Grotesque 800**, letter-spacing −0.03 a −0.05 em, line-height ~0.95.
- Cuerpo: **Inter** 400–700.
- Radios: tarjetas 24–32 px, filas 20 px, botones en píldora (altura 56–60 px).
- Barra de navegación flotante: píldora de 72 px, a 16 px de los bordes y 24 px del fondo. Inicio, Explorar, botón naranja circular de 56 px para Calificar y Perfil.
- Áreas táctiles de mínimo 44 px. Texto con contraste AA sobre el fondo oscuro.

## Fotos

Las fotos son placeholders `[FOTO: nombre.jpg]`. Cuando lleguen las imágenes reales van con estos nombres:
`hero-latte.jpg`, `feed-latte.jpg`, `feed-coldbrew.jpg`, `listo-cup.jpg`, `cafe-tostador-norte.jpg`, `cafe-la-mesa.jpg`, `cafe-barra-664.jpg`, `cafe-grano-fino.jpg`, `cafe-checkin-1.jpg`, `avatar-ana.jpg`, `avatar-luis.jpg`, `avatar-misa.jpg`, `avatar-rafa.jpg`, `texture-beans.jpg`.

Los nombres de cafeterías y usuarios en los mockups son de ejemplo; en la app salen del API.

## Contrato del API — Bebidas

"¿Dónde hay Honey Cinnamon Latte?" Cada lugar tiene su menú de bebidas; se llena solo con el texto `drink` de los check-ins (se agrupa por nombre sin mayúsculas ni acentos: "Latte", "latté" y " LATTE " son la misma bebida en un lugar) o a mano con `POST /v1/cafes/:id/drinks`. Las calificaciones de una bebida son las de los check-ins que la mencionan en ese lugar.

Bebida (`drink`):

```json
{ "id": 12, "name": "Honey Cinnamon Latte", "category": "coffee", "rating_avg": 4.25, "checkins_count": 2 }
```

`category` es `coffee` o `beer` (el `kind` del lugar). `rating_avg` es `null` si nadie la ha calificado. `name` es como la escribió la primera persona.

- `GET /v1/drinks/search?q=honey cinnamon&kind=coffee&lat=32.52&lng=-117.03&city=tijuana` — público. Encuentra las bebidas cuyo nombre contiene todas las palabras de `q` en cualquier orden ("honey cinnamon", "cinnamon latte" y "CINNAMON látte" encuentran "Honey Cinnamon Latte"). `kind`, `lat`/`lng` y `city` (default `tijuana`) son opcionales. Orden: nombre exacto, luego empieza con la frase, luego la contiene, luego solo tiene las palabras; después `rating_avg` y `checkins_count` de la bebida (mayor primero) y al final la distancia si mandas `lat`/`lng`. Máximo 50. Sin `q` regresa `items: []`.

  ```json
  { "items": [ { "drink": { "id": 12, "name": "Honey Cinnamon Latte", "category": "coffee", "rating_avg": 4.25, "checkins_count": 2 },
                 "cafe": { "id": 3, "kind": "coffee", "place_id": "ChIJ…", "name": "Milo & Rocco", "address": "…", "lat": 32.52, "lng": -117.03, "city": "tijuana",
                           "rating_avg": 4.4, "checkins_count": 9, "score": 4.21, "distance_m": 350, "rank": null, "photo_url": "https://…" } } ] }
  ```

  `cafe` es el mismo objeto de `GET /v1/cafes/:id`, con `distance_m` cuando hay `lat`/`lng` y `rank` siempre `null` aquí.
- `GET /v1/drinks/suggest?q=cinn&kind=coffee` — público, para autocompletar mientras se escribe. Nombres distintos en todos los lugares, con en cuántos lugares hay; máximo 10. Sin `q` regresa los más comunes.

  ```json
  { "items": [ { "name": "Honey Cinnamon Latte", "places_count": 3 }, { "name": "Cinnamon Roll Latte", "places_count": 1 } ] }
  ```
- `GET /v1/cafes/:id/drinks` — público. El menú del lugar, más pedidas primero: `{ "items": [ <drink>, … ] }`.
- `POST /v1/cafes/:id/drinks` `{ "name": "Americano" }` — con sesión. Agrega una bebida al menú sin calificarla. Idempotente por nombre normalizado: `201` con la bebida nueva, `200` con la que ya estaba. Nombre de 2 a 60 caracteres (si no, `422`).
- Check-in: `POST /v1/checkins` sigue recibiendo `drink` como texto libre; el check-in en JSON trae además `drink_id` (la bebida del menú a la que se ligó, `null` si no hay bebida o tiene menos de 2 caracteres).

Los endpoints públicos tienen límite por IP (120/min búsqueda y autocompletar, 300/min menú); al pasarse regresan `429`. Ninguno expone emails.

## Amigos

**Amigo = follow mutuo**: tú sigues a esa persona y ella te sigue a ti. Seguir no pide aprobación y todo lo demás sigue siendo público (mapa, feed de la ciudad, perfiles, fichas y promedios).

- `GET /v1/feed?scope=friends` trae solo check-ins de tus amigos más los tuyos. Seguir a alguien que no te sigue no lo mete a Amigos; si cualquiera de los dos deja de seguir, sale.
- `GET /v1/feed?scope=city` no cambia.
- Vacío de Amigos: "Aquí salen tus amigos: personas que sigues y te siguen." con un botón a la pestaña de la ciudad (Tijuana) para descubrir gente.
- En la notificación de follow, si aún no sigues de vuelta, el botón dice "Seguir también" con la pista "para ser amigos".

## Notificaciones

Avisos dentro de la app. Por ahora solo hay uno: **alguien te empezó a seguir** (`kind: "follow"`). Todo pide sesión (`401` sin token). No hay push todavía: los clientes consultan `unread_count` cada ~60 s mientras la app está al frente y al volver a ella.

Notificación:

```json
{ "id": 41, "kind": "follow", "created_at": "2026-12-01T10:32:00-08:00", "read": false,
  "actor": { "id": 7, "username": "ana", "display_name": "Ana", "avatar_url": "https://…",
             "checkins_count": 12, "cafes_count": 9, "following_count": 4, "followers_count": 10, "following": false },
  "subject": null }
```

- `actor` es el mismo objeto público de `GET /v1/users/:username` (nunca trae email). `actor.following` = si **tú** ya sigues a esa persona: si es `false` se muestra "Seguir también", si es `true` "Siguiendo". Si la persona dejó de seguirte la notificación se queda.
- `subject` es `null` en `follow`. Kinds futuros (p. ej. `checkin_at_your_place`) traerán ahí lo que la originó. **Ignora los `kind` que no conozcas** (no los muestres) para que una app vieja no se rompa.
- Seguir → dejar de seguir → volver a seguir en menos de 24 h no crea otra notificación. Seguirte a ti mismo no notifica.

Endpoints:

- `GET /v1/notifications?before=<id>` → `{ "items": [ <notificación>, … ], "next_before": 12 | null, "unread_count": 3 }`. Más nuevas primero, de 30 en 30; pide la siguiente página con `before=next_before`.
- `GET /v1/notifications/unread_count` → `{ "unread_count": 3 }`. Barato; límite de 240/min por usuario.
- `POST /v1/notifications/read` `{ "ids": [41, 40] }` → `{ "unread_count": 1 }`. Sin `ids` (o sin cuerpo) marca todas. Ids ajenos se ignoran.
- `GET /v1/me` trae además `"unread_notifications": 3` para pintar el badge al abrir la app sin otra llamada.

UI:

- Campana en el header (web de escritorio: junto a Calificar y el avatar; web móvil, iOS y Android: arriba a la derecha de Inicio). Badge naranja `#FF6A2B` con texto `#120E0B`, el número o "9+"; sin badge si es 0.
- Fila: avatar del actor (40 px), "**@ana** te empezó a seguir", tiempo relativo en texto secundario ("hace 5 min", "hace 2 h", "hace 3 d"), punto naranja si no está leída y botón píldora "Seguir también" (naranja) / "Siguiendo" (contorno). Tocar la fila abre el perfil.
- Al abrir la lista se marcan como leídas las que se ven. "Marcar todo como leído" llama a `read` sin `ids`.
- Vacío: "Aquí verás cuando alguien te siga."

## Café y cerveza

SpotMyBrew cubre cafeterías **y** cervecerías en un mismo mapa. El modelo y las rutas se siguen llamando `Cafe` / `/v1/cafes`; lo que distingue el tipo de lugar es `kind`.

### `kind`

| Valor | Etiqueta | Sustantivo | Color del pin | Bebidas sugeridas (chips al calificar) |
| --- | --- | --- | --- | --- |
| `coffee` (default) | Café | cafetería | `#FF6A2B` | Americano, Latte, Cappuccino, Cold brew, Otro |
| `beer` | Cerveza | cervecería | `#F2A93B` | IPA, Lager, Stout, Pale Ale, Sour, Otro |

`drink` sigue siendo texto libre (máx. 60); las listas de arriba solo son los chips de la UI. Cualquier `kind` desconocido o ausente se trata como `coffee`. En textos genéricos se dice "lugar(es)" ("Ya llevas 7 lugares en Tijuana", "Ver lugar"); "#N EN TIJUANA" y "¿No está? Agrégala" se quedan igual.

### Lectura pública (sin token)

No necesitan `Authorization`; si llega un token válido se comportan igual que antes (p. ej. `following` en perfiles). Un token inválido se ignora. Límite por IP con `rate_limit` (429 con `{ error }`).

| Endpoint | Notas |
| --- | --- |
| `GET /v1/cafes/:id` | Ficha. Incluye `kind` y `rank` dentro de su (ciudad, kind). |
| `GET /v1/cafes/:id/checkins?before=` | |
| `GET /v1/cafes/top?city=&kind=coffee\|beer&lat=&lng=` | Ranking por tipo. **Sin `kind` regresa café** (compatibilidad). Máx. 50. |
| `GET /v1/cafes/map?city=&kind=` | Nuevo, para el mapa. Sin `kind`: los dos tipos. Solo lugares con al menos una calificación, en orden de score. Máx. 1000. |
| `GET /v1/users/:username`, `GET /v1/users/:username/checkins` | Sin email ni `needs_username` (eso solo en `/v1/me`). |
| `GET /v1/feed?scope=city` | `scope=friends` sigue pidiendo sesión (401). |

`GET /v1/cafes/map` →

```json
{ "items": [
  { "id": 15, "kind": "beer", "name": "Cervecería Insurgente", "address": "Calle Ignacio Comonfort 2012, Zona Río",
    "lat": 32.5218, "lng": -117.0232, "rating_avg": 4.81, "checkins_count": 8, "rank": 1, "photo_url": null }
] }
```

`rank` es la posición dentro de su `kind` (sin filtro puede haber un #1 de café y un #1 de cerveza).

### Con sesión

- `Cafe` (ficha, top, búsqueda local) y `Place` (`/v1/places/nearby`, `/v1/places/search`) traen `kind`. El `cafe` dentro de cada check-in también trae `kind`.
- `GET /v1/places/nearby?lat=&lng=&kind=` y `GET /v1/places/search?q=&lat=&lng=&kind=`: café y cerveza en **una sola** llamada a Google. Tipos de Google (Places API New, tabla A) → `kind`: `coffee_shop`, `coffee_roastery`, `coffee_stand`, `cafe` → `coffee`; `brewery`, `brewpub`, `beer_garden`, `pub`, `gastropub`, `irish_pub`, `bar` → `beer` (manda `primaryType`). Lo que no sea ni café ni cerveza no se regresa.
- `POST /v1/checkins { place_id }`: si el lugar no existía se crea con el `kind` que dio Google.
- `POST /v1/cafes` (alta manual, "¿No está? Agrégala"):

```json
{ "cafe": { "name": "Bodega 664", "lat": 32.5201, "lng": -117.0302, "kind": "beer" },
  "user_lat": 32.52, "user_lng": -117.03 }
```

`kind` opcional (default `coffee`). `user_lat`/`user_lng` = tu ubicación actual, **obligatorios**: sin ellos → 422 `{ "error": "Necesitamos tu ubicación para dar de alta un lugar" }`; si el lugar queda a más de 300 m de ti → 422 `{ "error": "El lugar tiene que estar a menos de 300 m de ti…" }`. En la web el formulario solo aparece con permiso de ubicación; el pin se puede arrastrar hasta 150 m.

### Sin cuenta

Se puede ver el mapa, "Cerca de mí" (con `/v1/cafes/map` ordenado por distancia en el cliente, sin Google), Explorar, fichas y perfiles. Calificar, comentar y seguir mandan a `/entrar?next=<ruta>` y regresan ahí al terminar.
