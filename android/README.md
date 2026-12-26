# SpotMyBrew Android

App nativa en Kotlin + Jetpack Compose de SpotMyBrew. Habla con el API de `spotmybrew-api`.

## Abrir el proyecto

Ábrelo en Android Studio (Ladybug o más nuevo): descarga Gradle 8.11 y las dependencias solo.
Si prefieres terminal, genera el wrapper una vez con `gradle wrapper` y luego:

```bash
./gradlew assembleDebug
./gradlew test
```

- Debug apunta a `http://10.0.2.2:3000/` (el API corriendo en tu compu, visto desde el emulador).
- Release apunta a `https://api.spotmybrew.com/`.
- Application ID: `com.spotmybrew.app`, minSdk 26.

## Estructura

| Carpeta | Qué hay |
| --- | --- |
| `data/` | `ApiClient` (Retrofit + kotlinx.serialization, bearer token, subida directa de fotos con progreso), modelos (`Kind` café/cerveza, bebidas), `TokenStore` (token cifrado con Android Keystore), ubicación, `Geo` (recorte a 150 m), `Photos` (2000 px, JPEG q80, EXIF) |
| `car/` | Android Auto: cafeterías cerca en mapa y lista, y ruta en la app de mapas del coche. Sin cervecerías |
| `ui/` | Tema, navegación con barra inferior, formato |
| `ui/components/` | Estrellas, selector de estrellas con medias, tarjetas, filas, badges de tipo, cuadrícula y visor de fotos, mapa con pin (`PinMap`) |
| `ui/screens/` | Entrar, Bloqueo, Inicio, ¿Dónde estás?, Estrellas, Listo, Lugar, Explorar, Mapa, Avisos, Personas, Seguidores, Les gustó, Perfil, Buscar lugar o bebida y Agregar lugar |

## Café y cerveza

- Cada lugar trae `kind` (`coffee` | `beer`); un valor desconocido o ausente se lee como café (`coerceInputValues`).
- Explorar filtra con los chips Todo · Café · Cerveza. "Todo" junta los dos rankings por `score` (el API rankea por tipo).
- Al calificar: chips por tipo, el menú del lugar (`GET /v1/cafes/:id/drinks`) y "Otro" con autocompletar (`GET /v1/drinks/suggest`).
- Buscar lugar o bebida: `GET /v1/drinks/search` (con ubicación si ya hay permiso) más lugares por nombre.
- Agregar lugar solo con permiso de ubicación; el pin se arrastra hasta 150 m y se manda `user_lat`/`user_lng`.
  El mapa usa tiles raster de OpenStreetMap con Coil (sin API key ni dependencias nuevas), invertidos con un `ColorMatrix`
  para que se vean Night Roast, con atribución y `User-Agent` propio como pide la política de tiles de OSM.
- Fotos: galería (Photo Picker) o cámara (`TakePicture` + `FileProvider`, sin permiso de cámara), reducidas antes de subir.

## Contrato v4

- **Mapa** (pestaña Mapa): MapLibre Native (`org.maplibre.gl:android-sdk` 13.0.2, la última que no sube Kotlin/stdlib) con el estilo
  Dark Matter de CARTO (sin key, atribución visible). `GET /v1/cafes/map?lat&lng&radius_m&kind`; chips de radio 500 m–10 km (2 km),
  "Buscar en esta zona", hoja "N lugares en X km", chip "Mis favoritos". Sin permiso centra en Tijuana y lo dice.
- **Avisos**: campana con badge en Inicio y Perfil; `unread_count` cada 60 s con la app al frente. Kinds `follow` y `like`; los demás se ignoran.
- **Personas**: buscar personas, Seguidores/Siguiendo con buscador y páginas, Quitar seguidor y Bloquear. Cambios optimistas.
- **Likes**: corazón en cada calificación (feed, lugar, historial, visor) y "Les gustó".
- **Favoritos**: marcador (no corazón) en lugares y bebidas; "FAVORITOS" en mi perfil.
- **Google Maps**: "EN GOOGLE MAPS" en las búsquedas; un toque hace `POST /v1/cafes/from_place`.
- **Global**: nada dice Tijuana fijo; ranking y feed "Cerca" con tu ubicación (`area_name`).
- **Huella o rostro** (`androidx.biometric` 1.1.0): el token se cifra con una llave del Keystore que pide BIOMETRIC_STRONG en cada uso
  y se invalida con huellas nuevas; se pide al abrir en frío o tras 5 min en segundo plano.

## Contrato v6 (1.3.0 · versionCode 8)

- **Idiomas**: todos los textos en `res/values/strings*.xml` (español, fuente) y `res/values-en/` (inglés). La lista única
  está en `data/Languages.kt`. **Agregar un idioma** = crear `res/values-xx/` con las mismas llaves + una entrada en
  `Languages.all` (`locales_config.xml` para Android 13+ se genera solo: `generateLocaleConfig`; `LanguagesTest` revisa
  que carpetas y lista coincidan). El idioma se elige en el primer arranque (antes del correo, preseleccionado el del
  sistema) y en Configuración → Idioma; cambia al instante con `AppCompatDelegate.setApplicationLocales` sin cerrar
  sesión, se guarda con `PATCH /v1/me/settings {locale}` y viaja en `Accept-Language`. El AAB no se parte por idioma.
  La capa de datos regresa `UiText` (ids de recursos) para poder probarla en JVM.
- **Configuración** (Perfil → engrane): Idioma · Notificaciones (un switch por tipo) · Privacidad → Comentarios ·
  huella/rostro · Cuenta (cerrar sesión, legales, eliminar cuenta).
- **Inicio "Para ti"** (`scope=for_you` + `cursor`), banner de repost, botones like · comentar · repost; hoja de comentarios.
- **Push (FCM)**: el build funciona **sin** `app/google-services.json` (push apagado, `BuildConfig.PUSH_ENABLED=false`).
  Con el archivo se aplica el plugin `com.google.gms.google-services` y se activa solo. El archivo está en `.gitignore`.
  Pantalla previa al permiso después de entrar, POST_NOTIFICATIONS en 13+, canales `social`/`friends`/`places`,
  `POST /v1/devices` con el token, `DELETE /v1/devices/:token` al cerrar sesión; tocar el push abre su `target`.
- API local en otro puerto: `./gradlew installDebug -PapiUrl=http://10.0.2.2:3100/`.

### Activar push (dueño)
1. Firebase console → proyecto (o crea uno) → Agregar app Android con package `com.spotmybrew.app`.
2. Descarga `google-services.json` y ponlo en `android/app/google-services.json` (no se sube a git).
3. En el API (DO): `FCM_PROJECT_ID` = id del proyecto y `FCM_SERVICE_ACCOUNT_JSON` = JSON de una cuenta de servicio
   (Configuración del proyecto → Cuentas de servicio → Generar nueva clave privada) con permiso de Firebase Cloud Messaging.
4. `./gradlew bundleRelease` y sube el AAB.

## Contrato v7 (filtros, chat, compartir posts)

- **Filtros de foto**: `data/PhotoFilters.kt` define los 8 filtros como datos (mismos números que iOS) y los convierte en
  una sola matriz de color 4×5; la vista previa la pinta la GPU (`ColorFilter.colorMatrix`) y al exportar se usa la misma
  matriz (`ColorMatrixColorFilter`). El desvanecido (curva de tonos en iOS) es su ajuste lineal. Editor en
  `ui/components/PhotoFilterEditor.kt` (tira con miniaturas, Ajustes, mantener = original); lo usan Calificar y el chat.
- **Chat**: modelos/cuerpos/lógica en `data/Chat.kt`, Action Cable en `data/ActionCable.kt` (WebSocket de OkHttp a
  `wss://<API>/cable?token=…`, `UserChannel`, watchdog de 15 s sin ping, reintentos 1–30 s, acciones `typing`/`viewing`),
  estado compartido en `ChatStore` (no leídos, quién escribe; conectado solo con la app visible). Sin socket, la
  conversación abierta se consulta cada 5 s. Pantallas en `ui/screens/ChatScreens.kt`. Push `kind: message` abre la conversación
  (canal "Mensajes"; no se muestra si ya la estás viendo).
- **Video en el chat**: de la galería o grabado con la cámara del sistema (≤ 60 s); se recorta a 60 s y se comprime a
  H.264 720p MP4 con `VideoPrep` (abajo) antes de subirlo, con póster.
- **Compartir posts**: avión de papel en cada calificación → hoja "Enviar a…" (`ui/components/ShareSheet.kt`).
- **Logo**: `BrandLogo` (`res/drawable-nodpi/brand_logo.png`, el de `web/public/brand/`) en Entrar, Bloqueo y Configuración; splash con el logo.

## Stories, Archivo y Destacadas (contrato v7 §3 y v8 §1)

- **Datos**: `data/Stories.kt` (story, rail, Archivo, "Visto por", cuerpos, `StoryLogic`: vivas, tú primero, anillo sin ver,
  siguiente/anterior, barras, tiempo que queda, días del Archivo), `data/Highlights.kt` (`HighlightLogic`), `data/VideoLimits.kt`
  (límites puros: stories ≤ 30 s como iOS y el API, chat ≤ 60 s, ≤ 50 MB, 720p) y `data/VideoPrep.kt` (Media3 Transformer:
  recorta, comprime a H.264 720p/AAC MP4 y saca el póster). Pruebas: `StoriesTest`, `HighlightsTest`, `VideoLimitsTest`.
- **Pantallas** en `ui/stories/`: rail arriba de Inicio (`StoryRail`, "Tu story" con "+", se oculta si el API no tiene stories),
  cámara (`StoryComposer`: CameraX, tocar = foto, mantener = video ≤ 30 s, frontal/trasera, flash; galería; filtros del
  editor de v7 en fotos; texto ≤ 200, lugar y bebida), visor (`StoryViewer`: tocar a los lados, mantener = pausa, deslizar
  abajo = cerrar, a los lados = otra persona; ExoPlayer con silenciar; responder = DM `story_reply`; ⋯ Destacar / Archivo /
  Borrar o Reportar / Borrar (admin); "Visto por N" con la hora), `StoryArchive` (Perfil › reloj; mantener = Destacar;
  estrella = nueva destacada) y `Highlights` (fila en perfiles, "+ Nueva" → stories → nombre → portada, "Destacar",
  editar: nombre, portada, quitar stories, borrar; mantener un círculo = editar o mover). Desde una destacada no se marca
  como vista ni se contesta.
- **Permisos**: CAMERA y RECORD_AUDIO (el micrófono es opcional). Con CAMERA en el manifiesto, la cámara del sistema
  (calificar, avatar, chat) también lo pide: `rememberCameraGate` lo solicita antes de abrirla.
- **Push**: iOS no tiene avisos propios de stories; la respuesta a una story llega como `message` (ya enruta al chat).

### Modo de ejemplo (solo debug)

Sin backend ni cuenta: `DebugHooks` (en `src/debug`) mete un interceptor de OkHttp con datos de ejemplo. En release no existe.

```bash
adb shell am start -n com.spotmybrew.app/.MainActivity --ez mock true --es screen chat --ei conversation 2
```

Pantallas: `feed`, `filters` (`--es filter espresso`, `--ez adjust true`), `inbox` (`--es folder strangers`),
`chat` (`--ei conversation 1|2|3`, `--ez typing true`), `chatInfo`, `newConversation`, `share`, y de stories:
`storyViewer` (`--es user ana|beto|caro|luis|rafa`), `storyViewers`, `destacar`, `storyCamera`, `storyEditor`, `archive`,
`highlights`, `userHighlights`, `newHighlight`, `openHighlight`, `editHighlight`. El video de ejemplo es
`cache/mock/story.mp4` si lo copias con `adb push` + `run-as` (si no, se ve el póster). Las subidas también son de mentira.

## 1.5.0 (contratos v8–v10 · versionCode 10)

- **Perfil** (`ui/screens/ProfileScreen.kt`, como iOS 1.5.0): encabezado centrado (foto con cámara solo en el tuyo, nombre,
  @ con candado si es privada, Calificaciones · Lugares · Seguidores · Siguiendo), acciones (Seguir/Solicitado/Siguiendo +
  Mensaje + ⋯, o Editar perfil + Invitar), Destacadas, pestañas fijas Posts · Fotos (3 columnas, 2 dp) · Favoritos (solo el
  tuyo). En Posts del perfil el repost va arriba de la tarjeta ("↻ Reposteaste" / "↻ @x reposteó"); en Inicio, adentro.
  Esqueleto mientras carga, estados vacíos y botón de regresar en perfiles empujados.
- **Seguir** (`data/Privacy.kt`, `ui/components/Follow.kt`): estado compartido en `Session.follows`
  (`follow_status` → `none|requested|following`); "Solicitado" a cuentas privadas, tocarlo cancela.
- **Cuenta privada**: Configuración › Privacidad (confirma al apagarla si hay solicitudes), "Cuentas bloqueadas",
  "Solicitudes (N)" en Avisos con Aceptar/Rechazar, kinds `follow_request`/`follow_accepted`/`invite_joined`, perfil con candado
  (también si el API contesta 403 `private_account`).
- **Sugerencias e invitaciones** (`data/Discovery.kt`, `ui/components/Suggestions.kt`): carrusel en Inicio después de la 3.ª
  tarjeta (arriba si sigues a < 3), lista en Buscar personas con la caja vacía y "Gente para seguir"; Invitar abre la hoja de
  compartir con el texto + `invite_url`.
- **Volver arriba**: tocar la pestaña activa → si hay pantallas empujadas regresa a la raíz; si no, sube (Inicio y Perfil recargan).

### App Links (`/u/x`, `/i/x`)

El manifiesto declara `autoVerify` para `https://spotmybrew.com` y `www` en `/u/*` y `/i/*`. `/u/x` abre el perfil; `/i/x`
sin sesión guarda quién invitó (30 días) y lo manda como `ref` al verificar el código ("Te invitó @x" en Entrar); con
sesión abre su perfil. **Falta la verificación**: cuando exista la llave de firma, la web debe servir
`https://spotmybrew.com/.well-known/assetlinks.json` (JSON, `Content-Type: application/json`, sin redirecciones, también
en `www`):

```json
[{
  "relation": ["delegate_permission/common.handle_all_urls"],
  "target": {
    "namespace": "android_app",
    "package_name": "com.spotmybrew.app",
    "sha256_cert_fingerprints": ["AA:BB:…:FF"]
  }
}]
```

La huella es la SHA-256 del certificado con el que Play **firma la app** (Play Console › Configuración › Integridad de la
app › Certificado de la llave de firma de apps). Si también instalas builds firmadas con la llave de subida, agrega su
huella (`keytool -list -v -keystore upload.jks`) a la lista. Probar: `adb shell pm verify-app-links --re-verify
com.spotmybrew.app` y `adb shell pm get-app-links com.spotmybrew.app`. Sin el archivo, los links abren el navegador
(o el selector de apps).

### Lugares cerca de ti (contrato v9)

- `nearby/NearbyMonitor.kt`: un solo dueño y un `Mutex` para prender, apagar, refrescar y atender eventos (nada corre a la vez).
  Con el interruptor apagado nunca se crea ni se toca el `GeofencingClient`. 19 lugares (150 m) + 1 región de 3 km centrada en
  ti para refrescar, como iOS (Android permite 100). `GET /v1/nearby/watchlist` con lat/lng de 2 decimales.
- Permisos: ubicación precisa → explicación → "Permitir todo el tiempo" → notificaciones. Si algo falta, se queda apagado y
  explica con "Abrir ajustes". Se guarda en `push.nearby` (PATCH /v1/me/settings) y se sincroniza al abrir (máx. cada 6 h).
- Avisos locales (canal "Lugares cerca de ti") con los textos y límites de iOS (`data/Nearby.kt`, probados en `NearbyTest`):
  1 al día, el mismo lugar no en 7 días; "¿Sigues en…?" a los 15 min con `AlarmManager.setAndAllowWhileIdle` (cuenta aparte,
  1 al día; se cancela al salir). Tocar abre el lugar o Calificar con el lugar puesto.
- Reinicio / actualización: `NearbyBootReceiver` vuelve a registrar la lista guardada. Cerrar sesión (o 401) lo apaga.
- Sin Google Play services el interruptor avisa y no se prende.

### Modo de ejemplo (1.5.0)

`--es screen` `profile`, `otherProfile` (`--es user ana`), `lockedProfile` (@sofi, privada), `suggestions`, `peopleSearch`,
`notifications`, `requests`, `blocked`, `settings` (`--es flag nearbyRationale|nearbyDenied`).

## A Play Console (internal testing)

1. Copia `keystore.properties` (llaves: `storeFile`, `storePassword`, `keyAlias`, `keyPassword`) a `android/keystore.properties`.
   La llave de subida y una copia de ese archivo viven fuera del repo, en `~/keystores/spotmybrew/`; ninguno se sube a git.
   Sin el archivo el build funciona, pero el AAB sale sin firmar.
2. `./gradlew bundleRelease` y sube el `.aab` al track de internal testing.
