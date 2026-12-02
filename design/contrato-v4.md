# SpotMyBrew — contrato v4 (mapa con radio, personas, seguidores, likes, notificaciones)

Todas las respuestas en JSON snake_case. `user` público = forma actual de ApiJson.user (username, display_name, avatar_url, checkins_count, cafes_count, followers_count, following_count…) SIN email. Con sesión, cada user en listas agrega:
`following` (yo lo sigo), `follows_you` (me sigue), `blocked` (yo lo bloqueé). Nunca incluir usuarios que me bloquearon o que bloqueé en búsquedas/listas (excepto en una lista de bloqueados futura).

## 1. Mapa con radio
GET /v1/cafes/map?city=tijuana&kind=coffee|beer&lat=&lng=&radius_m=   (público, rate_limit)
- Sin lat/lng/radius_m: comportamiento actual (lugares con ≥1 check-in de la ciudad).
- Con lat, lng y radius_m (entero 100..20000): TODOS los lugares de nuestra base dentro del radio (aunque no tengan calificaciones), cualquier ciudad, filtrados por kind si viene. Cada item como hoy (id, kind, name, address, lat, lng, rating_avg|null, checkins_count, rank|null, photo_url|null) + `distance_m`. Orden por distancia. Máx 500. Usar bounding box + Geo.distance_m (no hace falta PostGIS).
- Respuesta: { items: [...], center: {lat,lng}, radius_m }.

## 2. Personas
GET /v1/users/search?q=&limit=20   (público con rate_limit; q ≥ 1 char, coincide al inicio o dentro de username o display_name, sin importar acentos/mayúsculas; orden: username empieza con q, luego más seguidores) → { items: [user] }
GET /v1/users/:username/followers?q=&before=<follow_id>   (auth) → { items: [user + follow_id], next_before }
GET /v1/users/:username/following?q=&before=<follow_id>   (auth) → igual
- Paginado 30, más recientes primero. `q` filtra dentro de la lista.
DELETE /v1/users/:username/follower   (auth) → quita a esa persona de MIS seguidores (borra su follow hacia mí). 204.
Ya existen: POST/DELETE /v1/users/:username/follow, POST/DELETE /v1/users/:username/block.

## 3. Likes en calificaciones (check-ins)
POST   /v1/checkins/:id/like   (auth) → { liked: true,  likes_count }
DELETE /v1/checkins/:id/like   (auth) → { liked: false, likes_count }
GET    /v1/checkins/:id/likes?before=  (público) → { items: [user], next_before }
- Idempotentes. Tabla likes (user_id, checkin_id, unique). checkins.likes_count (contador, recalculado en after_create/after_destroy como el resto del proyecto).
- JSON de check-in agrega `likes_count` (siempre) y `liked` (solo con sesión, bool).
- No se puede dar like si hay bloqueo en cualquier dirección (422).
- Notificación kind "like" para el autor del check-in (no si es uno mismo). Dedupe por (actor, check-in): volver a dar like no crea otra.

## 4. Notificaciones
Kinds: "follow" (existente) y "like".
Item: { id, kind, created_at, read, actor: user(+following), subject }
- follow: subject = null
- like: subject = { type: "checkin", id, cafe: {id, name, kind}, drink|null, rating, photo_url|null }
Endpoints existentes: GET /v1/notifications?before=, GET /v1/notifications/unread_count, POST /v1/notifications/read {ids?}. GET /v1/me incluye unread_notifications.
Los clientes ignoran kinds desconocidos.

## Copy (español)
- "@ana le dio like a tu calificación de Latte en Café La Mesa" / sin bebida: "…a tu calificación en Café La Mesa"
- "@ana te empezó a seguir"
- Botones: Seguir · Siguiendo · Seguir también · Dejar de seguir · Quitar seguidor · Bloquear · Desbloquear
- Listas: "Seguidores", "Siguiendo", buscador "Buscar en seguidores…"
- Búsqueda de personas: "Buscar personas"
- Mapa: chip de radio "500 m · 1 km · 2 km · 5 km · 10 km" (o slider), "Buscar en esta zona" cuando mueves el mapa, contador "N lugares en X km".

## 5. Favoritos (lugares y bebidas)
Privados: solo los ve su dueño.
POST   /v1/cafes/:id/favorite    (auth) → { favorited: true }
DELETE /v1/cafes/:id/favorite    (auth) → { favorited: false }
POST   /v1/drinks/:id/favorite   (auth) → { favorited: true }     (la bebida específica de ese lugar)
DELETE /v1/drinks/:id/favorite   (auth) → { favorited: false }
GET    /v1/me/favorites?type=cafe|drink&lat=&lng=&before=   (auth)
- type=cafe  → { items: [ cafe (+distance_m si lat/lng) + favorited_at ], next_before }
- type=drink → { items: [ { drink, cafe, favorited_at } ], next_before }
- Sin type: { cafes: [...primeros 30], drinks: [...primeros 30] }
- Paginado 30 por `before` = id del favorito, más recientes primero.
- Tabla favorites (user_id, favoritable_type "Cafe"|"Drink", favoritable_id, created_at), índice único.
- Con sesión, cada cafe en cualquier respuesta agrega `favorited` (bool) y cada drink agrega `favorited` (bool). Sin N+1 (precargar ids del usuario).
- Borrar cuenta borra sus favoritos. Si se borra un lugar o bebida, se borran sus favoritos.

Copy: corazón/estrella "Guardar en favoritos" / "En favoritos". Sección "FAVORITOS" en Perfil (pestañas Lugares · Bebidas), solo en mi perfil. En el mapa, filtro "Mis favoritos".

## Notas del API

- **Mapa (§1)**: el modo por radio se activa cuando viene `radius_m`. Si `radius_m` no es numérico o `lat`/`lng` faltan o son inválidos → 422. Si `radius_m` es numérico pero fuera de 100..20000 se ajusta (clamp) al límite y la respuesta trae el `radius_m` usado. Sin `radius_m` (aunque vengan `lat`/`lng`) es el comportamiento anterior y la respuesta solo trae `items`. `rank` es la posición del lugar en el ranking de su propia ciudad y tipo (null sin calificaciones). Empates de distancia se ordenan por id.
- **Personas (§2)**: `q` vacío (o solo espacios/`@`) → `{items: []}` con 200. `limit` se ajusta a 1..50. Los usuarios sin username (aún en registro) no salen en la búsqueda. En listas, el propio usuario (si aparece) no trae `following`/`follows_you`/`blocked`, igual que en `GET /v1/users/:username`. `GET /v1/users/:username` con sesión ahora también trae `follows_you`. El username `search` queda reservado (choca con la ruta). Seguidores/siguiendo de un usuario inexistente → 404. `DELETE …/follower` es idempotente (204 aunque no te siguiera).
- **Likes (§3)**: POST y DELETE regresan 200 siempre (también cuando ya estaba / no estaba). 404 si el check-in no existe. Se puede dar like a tu propia calificación (no genera aviso). Quitar el like no borra el aviso; volver a darlo no crea otro. Bloquear borra los likes entre los dos en ambos sentidos y sus avisos `like`. `GET …/likes` pagina por id del like (`next_before`), 30 por página, y con sesión excluye usuarios con bloqueo de por medio. Borrar un check-in borra sus likes y sus avisos.
- **Favoritos (§5)**: POST/DELETE regresan 200 siempre (idempotentes); 404 si el lugar o bebida no existe. `type` desconocido en `GET /v1/me/favorites` → 422. Sin `type` no hay `next_before` (son los primeros 30 de cada uno). Los items de lugar también traen `rank`, `photo_url` y `favorited: true`. `favorited` va en los objetos de lugar y bebida completos (`ApiJson.cafe`/`map_cafe`/`drink`, y los resultados de `places` que ya tenemos); los resúmenes de lugar dentro de un check-in o del `subject` de un aviso no lo traen.
- **Buscar lugares (§7)**: `q` vacío → `{items: [], source: "local"}`; 1–2 caracteres → solo nuestra base (`source: "local"`). Nuestros lugares coinciden por nombre sin acentos ni mayúsculas (máx. 20, más cercano primero si hay lat/lng; si no, más calificados); después van los lugares de Google que ya tenemos (aunque no coincidan por nombre), también como `spotmybrew`. Los items de Google traen además `rating_avg: null` y `checkins_count: 0` (forma de `ApiJson.place`). Ya no se mezclan las altas manuales cercanas en la búsqueda (sí en `nearby`). La caché vive en el `memory_store` de cada instancia. `from_place`: place_id que Google no encuentra o Google caído → 502 (mismo mensaje que al calificar).
- **Global (§8)**: `city` = llave normalizada (minúsculas, sin acentos con `I18n.transliterate`, espacios simples; si el nombre es de otro alfabeto se queda en minúsculas) de `addressComponents` (locality → administrative_area_level_2 → _1, `longText`); `city_name` = ese `longText` (Google lo da en español por `Accept-Language: es`, ej. "Ciudad de México"); `country_code` = `shortText` del componente `country`. `addressComponents` se pide en details/search/nearby (Essentials en Details, Pro en Text/Nearby Search: no sube el SKU que ya pagamos por displayName/primaryType). Si Google no trae ciudad (raro), mismo respaldo que el alta manual. Alta manual: ciudad del lugar **de Google** más cercano en nuestra base a ≤ 30 km (las altas manuales y los "otra" no cuentan); si no hay → `city: "otra"`, `city_name`/`country_code` null. **Desviación: no usamos Geocoding inverso** (la llave de Places no necesariamente tiene habilitada la Geocoding API; se puede agregar después). Migración: existentes `tijuana` → "Tijuana"/"MX"; cualquier otra ciudad → `initcap(city)` sin país. `top`: con lat/lng y **sin** `city` es por radio (`radius_km` numérico se ajusta a 1..100, inválido → 25; máx 50 lugares, solo calificados, bounding box + distancia exacta); si viene `city` explícita gana la ciudad (compatibilidad con apps anteriores) aunque vengan lat/lng. `area_name`: city_name más común entre los resultados (empate: el de mejor rank); sin resultados, el del lugar más cercano en toda la base (null si no hay o no hay lat/lng); sin lat/lng, el de los resultados o el de la ciudad pedida. El `rank` de la ficha/mapa/favoritos sigue siendo por ciudad y tipo (el del top por radio es la posición en esa lista). `feed?scope=nearby`: con lat/lng, check-ins de lugares a ≤ `radius_km` (1..200, default 50) de cualquier ciudad, `area_name` = city_name más común entre los lugares con check-ins del radio (o el más cercano); sin lat/lng (y `scope=city` o sin scope) = la ciudad (`city`, default Tijuana) con su `area_name`. `friends` no trae `area_name`. `drinks/search`: **ya no filtra por Tijuana** — sin `city` es global; con `city` filtra; con lat/lng primero las bebidas de lugares a ≤ 50 km (y entre ellas la mejor calificada), luego el resto. `places/search` sin lat/lng ya no mandaba `locationBias` (global); con lat/lng sesga 10 km; `places/nearby` siempre usa lat/lng del usuario; las llaves de caché incluyen lat/lng redondeados. `city_name`/`country_code` van en `ApiJson.cafe` (no en `map_cafe` ni en los resúmenes de check-in). El correo de código dice "Café y cerveza artesanal".

## 7. Buscar lugares con respaldo de Google Maps
Objetivo: buscas "Calendula"; si no está en SpotMyBrew, salen los resultados de Google Maps y lo agregas con un toque.

GET /v1/places/search?q=&lat=&lng=&kind=   — ahora PÚBLICO.
- q ≥ 3 caracteres para consultar Google (con 2 solo busca en nuestra base).
- Respuesta: { items: [...], source }. Cada item trae `source_item`: "spotmybrew" (ya existe: id, rating_avg, checkins_count, rank, favorited…) o "google" (id: null, place_id, name, address, lat, lng, kind, distance_m). Primero los nuestros, luego los de Google que no tengamos. Sin duplicados (por google_place_id).
- Costo: caché 24 h por (q normalizada, lat/lng redondeados a 2 decimales, kind); rate_limit 20/min por IP sin sesión y 60/min con sesión. Si Google falla, solo resultados locales (source "local").

POST /v1/cafes/from_place { place_id }   (auth, rate_limit 30/h por usuario)
- Crea el lugar desde Google (Cafe.from_place!) o regresa el existente. NO pide ubicación (Google ya confirma que existe). kind según los tipos de Google; si no es café ni cerveza → 422 "Ese lugar no es cafetería ni cervecería".
- 201 nuevo / 200 existente → cafe JSON.

UX en web / iOS / Android (buscador "Buscar lugar o bebida", búsqueda del mapa, paso 1 de calificar):
- Grupos: LUGARES (nuestros) · BEBIDAS · PERSONAS · "EN GOOGLE MAPS" (solo cuando hay resultados de Google que no tenemos), con el ícono del tipo y la dirección.
- Tocar un resultado de Google con sesión → POST from_place → abre la ficha del lugar nuevo (toast "Agregamos Calendula a SpotMyBrew"). Sin sesión → tarjeta con nombre/dirección y "Entra para agregarlo y calificarlo" (→ entrar?next=…).
- En la ficha nueva se puede calificar, guardar en favoritos, etc.
- "¿No está? Agrégalo" (alta manual con ubicación, 300 m) sigue existiendo como último recurso debajo de los resultados de Google.

## 8. Global: cualquier ciudad (no solo Tijuana)
Una amiga en Phoenix debe ver lo mejor cerca de ella, buscar y calificar allá. Tijuana deja de ser especial; solo es el centro por defecto si no hay ubicación.

Datos:
- `cafes.city` sale de Google (addressComponents: locality, si no administrative_area_level_2/1), en minúsculas sin acentos, más `cafes.city_name` (para mostrar, ej. "Phoenix") y `cafes.country_code` ("US"/"MX"). Los existentes se rellenan (tijuana / "Tijuana" / "MX"). Alta manual: ciudad del lugar Google más cercano en nuestra base (≤ 30 km); si no hay, Google Geocoding inverso si hay llave; si no, "otra".
- El score bayesiano sigue calculándose por (city, kind).

Endpoints (todos aceptan lat/lng; sin lat/lng se comportan como hoy con Tijuana):
- GET /v1/cafes/top?lat&lng&radius_km=25&kind → ranking de lugares dentro del radio (default 25 km, máx 100) por score; rank = posición en esa lista. Respuesta agrega `area_name` = city_name más común entre los resultados (ej. "Phoenix"); si no hay resultados, `area_name` del lugar más cercano o null.
- GET /v1/cafes/map: sin cambios (ya global con radius_m). Sin lat/lng y sin city: Tijuana.
- GET /v1/feed?scope=nearby&lat&lng&radius_km=50&before → check-ins de lugares dentro del radio (lo que hoy es "Tijuana"). `scope=city` se mantiene por compatibilidad. Respuesta agrega `area_name`.
- GET /v1/places/nearby y /search, /v1/drinks/search: usan lat/lng del usuario para sesgar; si no hay lat/lng, búsqueda global sin sesgo a Tijuana (Google Text Search sin locationBias).
- Cafe JSON agrega `city_name` y `country_code`.

Copy en clientes:
- "LO MEJOR DE TJ" → "LO MEJOR DE {AREA}" con area_name (fallback "LO MEJOR CERCA DE TI").
- Feed: pestañas "Amigos · Cerca" (antes "Tijuana"); "AHORA EN TIJUANA" → "AHORA EN {AREA}" / "AHORA CERCA DE TI".
- Listo: "Ya llevas N lugares" (sin "en Tijuana").
- Ficha: "#N EN {CITY_NAME en mayúsculas}".
- Mapa: centro = ubicación del usuario; si no la da, Tijuana con texto "Activa tu ubicación para ver lo que hay cerca de ti".
- Distancias: km/m para todos (sin millas por ahora).
