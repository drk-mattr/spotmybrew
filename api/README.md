# SpotMyBrew API

API JSON en Rails 8 para SpotMyBrew: calificar cafeterías como Untappd. La usan la web (`spotmybrew-web`), iOS (`spotmybrew-ios`) y Android (`spotmybrew-android`).

## Arrancar en local

```bash
bundle install          # genera Gemfile.lock — hay que commitearlo
bin/rails db:prepare
GOOGLE_PLACES_API_KEY=... bin/rails server
bin/rails test
```

Requiere Ruby 3.4, PostgreSQL 16 y libvips (para las variantes de fotos).

## Variables de entorno (producción)

| Variable | Para qué |
| --- | --- |
| `SECRET_KEY_BASE` | `bin/rails secret` |
| `DATABASE_URL` | Base `spotmybrew` en el cluster administrado de DO |
| `GOOGLE_PLACES_API_KEY` | Places API (New), restringida a esa API |
| `R2_ENDPOINT`, `R2_ACCESS_KEY_ID`, `R2_SECRET_ACCESS_KEY`, `R2_BUCKET` | Fotos y avatares en Cloudflare R2. Sin ellas `POST /v1/uploads` responde 503 `uploads_unavailable`. El SDK de AWS nunca consulta el instance profile (`AWS_EC2_METADATA_DISABLED=true`) |
| `SMTP_ADDRESS`, `SMTP_USERNAME`, `SMTP_PASSWORD`, `MAIL_FROM` | Correo con el código de acceso |
| `API_HOST`, `APP_HOST`, `WEB_ORIGINS` | Dominios (`api.spotmybrew.com`, `spotmybrew.com`) |
| `REPORTS_EMAIL` | Opcional. A dónde llega el aviso de cada reporte nuevo (sin ella no se manda correo; los reportes igual se guardan en `reports`) |
| `REVIEW_LOGIN_EMAIL`, `REVIEW_LOGIN_CODE` | Opcionales. Cuenta demo para App Review / Google Play (ver abajo) |
| `SHORT_LINK_SECRET` | Mismo valor que en la web (secreto de Wrangler). Con él, al servir `/s/<code>` la web manda IP, navegador, país y referrer del visitante para las analíticas; sin él los clics de la web se cuentan con los datos del servidor de la web |

### Cuenta demo para revisión de tiendas

Los revisores de Apple y Google no pueden recibir nuestro correo con el código. Si configuras **las dos** variables `REVIEW_LOGIN_EMAIL` (cualquier email, sin importar mayúsculas) y `REVIEW_LOGIN_CODE` (exactamente 6 dígitos), entonces para ese email `POST /v1/auth/code` no manda correo y `POST /v1/auth/verify` acepta solo ese código (comparación en tiempo constante, con el mismo límite de intentos). Los demás emails no cambian, y sin las variables no cambia nada. Pon los valores como secretos en App Platform y en las notas de revisión de App Store Connect / Play Console; no los commitees. Para desactivarla, borra las variables.

## Deploy

DigitalOcean App Platform con `.do/app.yaml` (`doctl apps create --spec .do/app.yaml`). El job `migrate` corre `db:prepare` antes de cada deploy. En Cloudflare, `api.spotmybrew.com` apunta como CNAME al dominio que da App Platform.

## Endpoints `/v1`

Auth: `Authorization: Bearer <token>`. Paginación por cursor con `?before=<id>` (la respuesta trae `next_before`).

| Método y ruta | Qué hace |
| --- | --- |
| `POST /v1/auth/code` `{email}` | Manda el código de 6 dígitos |
| `POST /v1/auth/verify` `{email, code}` | Regresa `{token, user}`; `user.needs_username` si es nuevo |
| `DELETE /v1/auth/session` | Cierra sesión |
| `GET/PATCH /v1/me` | Perfil propio (`username`, `display_name`, `avatar` = signed_id). Trae `unread_notifications` |
| `DELETE /v1/me` `{confirm: "ELIMINAR"}` | Borra la cuenta para siempre: sesiones, check-ins y fotos (se purgan de R2), follows y avisos en los dos sentidos, códigos de acceso. Los lugares y bebidas que dio de alta se quedan sin autor y se recalculan los promedios. 204; 422 sin la confirmación |
| `GET /v1/feed?scope=friends\|city` | Feed. `friends` = amigos (follow mutuo) + los míos; `city` es público |
| `GET /v1/places/nearby?lat=&lng=` | Cafeterías cercanas (Google + nuestros promedios) |
| `GET /v1/places/search?q=&lat=&lng=&kind=` | Público (20/min por IP sin sesión, 60/min por usuario con sesión). `{items, source}`: primero los nuestros (`source_item: "spotmybrew"`, nombre sin acentos ni mayúsculas, con `rank`, `photo_url` y `favorited` con sesión), luego los de Google que no tenemos (`source_item: "google"`, `id: null`, `place_id`). Sin duplicados por `google_place_id`. Google solo con `q` de 3+ caracteres; la respuesta de Google se cachea 24 h por (q normalizada, lat/lng a 2 decimales, kind). Si Google falla o `q` es corta: solo los nuestros, `source: "local"` |
| `POST /v1/cafes` `{cafe: {name, lat, lng, address}}` | Agregar cafetería a mano |
| `POST /v1/cafes/from_place` `{place_id}` | Agregar un lugar desde Google (30/hora por usuario), sin pedir ubicación. 201 nuevo, 200 si ya lo teníamos → cafe. 422 si Google dice que no es café ni cerveza; 502 si Google falla |
| `GET /v1/cafes/:id?lat&lng`, `/v1/cafes/:id/checkins`, `/v1/cafes/top?city&lat&lng` | Detalle, check-ins y ranking. La cafetería trae `rank` (posición en el top de su ciudad, `null` sin calificaciones), `photo_url` (foto del check-in más reciente) y `distance_m` si mandas `lat`/`lng` |
| `GET /v1/cafes/map?city=&kind=` | Público. Sin `radius_m`: los lugares calificados de la ciudad (`{items}`). Con `lat`, `lng`, `radius_m`: todos los lugares de la base dentro del radio (con o sin calificaciones, cualquier ciudad), más cercano primero, máx. 500, cada uno con `distance_m`: `{items, center: {lat, lng}, radius_m}`. `radius_m` fuera de 100..20000 se ajusta al límite; sin `lat`/`lng` válidos o `radius_m` no numérico → 422 |
| `POST/DELETE /v1/cafes/:id/favorite`, `/v1/drinks/:id/favorite` | Guardar / quitar de favoritos (privados). Idempotentes, 200 → `{favorited}` |
| `GET /v1/me/favorites?type=cafe\|drink&lat=&lng=&before=` | Mis favoritos, más recientes primero, de 30 en 30 por id del favorito. `type=cafe` → `{items: [cafe + favorited_at], next_before}`; `type=drink` → `{items: [{drink, cafe, favorited_at}], next_before}`; sin `type` → `{cafes, drinks}` (primeros 30 de cada uno). Con sesión, todo lugar y bebida en cualquier respuesta trae `favorited` |
| `POST /v1/uploads` `{blob: {filename, byte_size, checksum, content_type}}` | Subida directa a R2 → `signed_id`. 503 `{error, code: "uploads_unavailable"}` si en producción faltan `R2_ENDPOINT`/`R2_ACCESS_KEY_ID`/`R2_SECRET_ACCESS_KEY` o el SDK de AWS no puede firmar (se avisa una vez en el log) |
| `POST /v1/checkins` `{place_id \| cafe_id, rating, drink, note, photos}` | Crear check-in. `photos`: hasta 6 signed_id, la primera es la portada (`photo` con uno solo sigue sirviendo). Todo check-in en el JSON trae `likes_count`, y con sesión `liked` |
| `PATCH /v1/checkins/:id` `{rating?, drink?, note?, photos?}` | Editar mi check-in → `{checkin}` con `edited_at`. `photos` es la lista completa: `id` de las que se quedan y signed_id de las nuevas |
| `PATCH /v1/comments/:id` `{body}` | Editar mi comentario; trae `edited_at` y `can_edit` |
| `DELETE /v1/checkins/:id` | Borrar mi check-in (y sus likes y avisos) |
| `POST/DELETE /v1/checkins/:id/like` | Dar / quitar like. Idempotentes, 200 → `{liked, likes_count}`. 422 si hay un bloqueo entre tú y el autor. Dar like avisa al autor (kind `like`, uno solo por persona y check-in; nada si es tuyo) |
| `GET /v1/checkins/:id/likes?before=<like_id>` | Público. Quién dio like, más recientes primero, de 30 en 30: `{items: [user], next_before}` |
| `GET /v1/drinks/search?q=&kind=&lat=&lng=&city=` | Público. Dónde hay una bebida: `{items: [{drink, cafe}]}` (máx. 50) |
| `GET /v1/drinks/suggest?q=&kind=` | Público. Autocompletar nombres: `{items: [{name, places_count}]}` (máx. 10) |
| `GET /v1/cafes/:id/drinks` | Público. Menú del lugar, lo más pedido primero |
| `POST /v1/cafes/:id/drinks` `{name}` | Agregar bebida al menú sin calificarla (idempotente: 201 nueva, 200 si ya estaba) |
| `GET /v1/users/:username`, `/v1/users/:username/checkins` | Perfil público e historial. Con sesión, el usuario (aquí y en cualquier lista de personas) trae `following`, `follows_you` y `blocked` (no en uno mismo). Nunca trae email |
| `GET /v1/users/search?q=&limit=20` | Público (120/min por IP). Personas cuyo username o nombre contiene `q` (sin acentos ni mayúsculas, `@` opcional); primero las que tienen un username que empieza con `q`, luego las de más seguidores. `{items: [user]}` (máx. 50). Con sesión excluye a quien bloqueé o me bloqueó |
| `GET /v1/users/:username/followers?q=&before=`, `/following` | Con sesión. Más recientes primero, de 30 en 30 por id del follow: `{items: [user + follow_id], next_before}`. `q` filtra dentro de la lista. Sin usuarios con bloqueo de por medio |
| `DELETE /v1/users/:username/follower` | Quita a esa persona de mis seguidores (borra su follow hacia mí). 204, idempotente |
| `POST/DELETE /v1/users/:username/follow` | Seguir / dejar de seguir. Seguir le crea una notificación `follow` al otro usuario. 422 si hay un bloqueo entre los dos |
| `POST/DELETE /v1/users/:username/block` | Bloquear / desbloquear. Bloquear deja de seguirse en los dos sentidos y oculta sus check-ins (feeds, lugar, perfil) y avisos para quien bloquea. Con sesión, el usuario trae `blocked` |
| `POST /v1/reports` `{target_type: checkin\|user, target_id, reason: spam\|ofensivo\|inapropiado\|otro, details?}` | Reportar contenido (20/hora por usuario). Mismo reporte dos veces no duplica. Manda correo a `REPORTS_EMAIL` si está configurado |
| `GET /v1/notifications?before=<id>` | Mis notificaciones, más nuevas primero, de 30 en 30: `{items, next_before, unread_count}`. Kinds `follow` (`subject: null`) y `like` (`subject: {type: "checkin", id, cafe: {id, name, kind}, drink, rating, photo_url}`) |
| `GET /v1/notifications/unread_count` | `{unread_count}`. Barato, para polling (240/min por usuario) |
| `DELETE /v1/notifications/:id`, `DELETE /v1/notifications?up_to=<id>` | Borrar un aviso, o todos hasta ese id. Regresa `{unread_count}` |
| `POST /v1/notifications/read` `{ids?}` | Marca leídas esas `ids` (solo las mías); sin `ids`, todas. Regresa `{unread_count}` |
| `POST /v1/links` `{path, channel?}` | Link corto `https://spotmybrew.com/s/<code>` (código opaco de 7). `path`: `/cafeterias/<slug>`, `…?checkin=<public_id>`, `/u/<username>`, `/i/<username>` (o la URL completa de spotmybrew.com); tiene que existir. Uno por (usuario o sin sesión, destino, `channel`: web/ios/android). → `{code, url, path}` (201 nuevo, 200 existente). 30/min |
| `POST /v1/links/:code/open` `{via: app\|web, platform?}` | Cuenta un clic y regresa `{code, url, path}` para abrir el destino. Las apps lo llaman al abrir `/s/` (`via: app`); la web, al servir `/s/` (con `X-Short-Link-Secret` y los datos del visitante). Robots y vistas previas (WhatsApp, iMessage…) se cuentan aparte como `previews`. Privacidad: no se guardan IPs ni clics sueltos, solo totales por día; los únicos salen de un hash con llave diaria que se borra al día siguiente |
| `GET /v1/superadmin/links?days=30`, `/v1/superadmin/links/:code` | Superadmin. Totales, serie diaria (clics, únicos, aperturas en app, previews), desglose (app/web, plataforma, país, dominio de origen, canal, tipo de destino) y los 50 links más clicados |

## Decisiones

- Sin Redis ni workers: el recálculo de stats corre en el commit del check-in (un `SELECT` agregado + `UPDATE`), el correo sale con Active Job `:async`.
- Ranking con promedio bayesiano: `(5 × media_ciudad + Σ) / (5 + n)`.
- Si Google Places falla, `nearby` y `search` responden con las cafeterías de nuestra base (`source: "local"`).
- Bebidas: cada lugar tiene su menú (`drinks`) que arman los check-ins (`drink` se liga por nombre normalizado: minúsculas y sin acentos). La búsqueda es `LIKE '%palabra%'` por cada palabra sobre `normalized_name`, sin `pg_trgm`, para no pedir extensiones al usuario de la base; con pocos miles de bebidas sobra.
- Likes (`likes`, único por usuario y check-in) con contador `checkins.likes_count` recalculado en `after_create`/`after_destroy` del like. Bloquear borra los likes entre los dos (en ambos sentidos, con sus avisos) y corrige los contadores; borrar la cuenta borra sus likes igual.
- Favoritos (`favorites`, polimórfico `Cafe`\|`Drink`, único por usuario): `favorited` sale de `Current.favorite_ids`, una sola consulta por request con los ids del usuario. Se borran con la cuenta, el lugar o la bebida.
- Notificaciones en la base (`notifications`: `recipient`, `actor`, `kind`, `subject` polimórfico, `read_at`), creadas en `after_create` del modelo que las origina. Seguir → dejar de seguir → seguir dentro de 24 h no crea otra (se toca la que había). Sin push todavía: los clientes hacen polling de `unread_count`.
