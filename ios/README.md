# SpotMyBrew iOS

App nativa en SwiftUI (iOS 17+) de SpotMyBrew. Habla con el API de `spotmybrew-api`.

## Abrir el proyecto

El `.xcodeproj` se genera con [XcodeGen](https://github.com/yonaskolb/XcodeGen) a partir de `project.yml`:

```bash
brew install xcodegen
xcodegen generate
open SpotMyBrew.xcodeproj
```

Antes de correr en un iPhone, pon tu Team ID en `DEVELOPMENT_TEAM` dentro de `project.yml` (o en Xcode › Signing).

- Debug apunta a `http://localhost:3000`.
- Release apunta a `https://api.spotmybrew.com`.
- Bundle ID: `com.spotmybrew.app`.

## Estructura

| Carpeta | Qué hay |
| --- | --- |
| `App/` | Entrada, `AppState` (sesión, pestañas y navegación) |
| `Core/` | `APIClient` (/v1, bearer token en Keychain, subida directa de fotos a R2 con progreso), modelos, `PlaceKind` (café/cerveza), `Geo` (distancias y el pin de 150 m), `MapRadius` (radios del mapa), `SocialStore` (seguir, likes y favoritos al instante), avisos, `Biometrics` (Face ID y el token protegido), ubicación, formato y tema |
| `Components/` | Estrellas, selector de estrellas con medias, tarjetas, filas |
| `Views/` | Entrar, Inicio, Mapa (radio, pines y lista), ¿Dónde estás?, Agrega un lugar, Estrellas (con bebidas y foto), Listo, Lugar, Explorar, Buscar lugar o bebida (con EN GOOGLE MAPS), Perfil (con FAVORITOS), Avisos, Buscar personas, Seguidores/Siguiendo, Les gustó, el visor de fotos y el bloqueo con Face ID |
| `Resources/Fonts/` | Bricolage Grotesque e Inter (OFL), cortes estáticos instanciados de las variables de Google Fonts |

El diseño sigue `design/` (V2 "Night Roast"). Los mockups miden desde una pantalla de 844 pt; `Theme.top(_:)` convierte esas distancias a "debajo del área segura".

## Ver pantallas sin backend (solo Debug)

```bash
xcrun simctl launch booted com.spotmybrew.app -mock YES -screen cafe
```

Pantallas: `login`, `feed`, `map`, `explore`, `profile`, `where`, `addplace`, `rate`, `done`, `cafe`, `search`, `notifications`, `people`, `followers`, `following`, `likes`, `user`, `report`, `lock`, `faceidOffer`. Los datos de ejemplo (cafeterías, cervecerías, bebidas y fotos dibujadas) viven en `App/DebugLaunch.swift`, que no se compila en Release.

| Argumento | Qué hace |
| --- | --- |
| `-kind beer` | `rate`, `cafe` y `done` usan una cervecería; Explorar abre en Cerveza |
| `-rating 4` | Preselecciona estrellas en `rate` |
| `-photo YES` / `-autopublish YES` / `-uploadFail YES` | Foto elegida, publicar solo y hacer fallar la subida (para ver Reintentar) |
| `-screen filters` (`-filter espresso`, `-adjust YES`) | Editor de filtros sobre una foto de ejemplo; con `rate -photo YES -filter roast` la foto ya va filtrada |
| `-q latte` | Llena la búsqueda |
| `-location denied\|undetermined` | Finge el permiso de ubicación (`addplace`) |
| `-placeName "Lejos"` | Llena el nombre en `addplace`; con "Lejos" el alta responde el 422 del API |
| `-viewer YES` | Abre el visor de fotos en `cafe` o `profile` |
| `-mapCard YES` / `-mapList YES` / `-mapMoved YES` / `-mapFavorites YES` | Mapa con la tarjeta de un lugar, la lista abierta, "Buscar en esta zona" o el filtro Mis favoritos |
| `-city phoenix` | Los mismos datos en Phoenix (ubicación, nombres, `city_name` y `area_name`) para probar que nada está fijo en Tijuana |
| `-emptyNotifications YES` | Avisos vacíos |
| `-q calendula -autoAdd YES` | En `search` o `where`, muestra EN GOOGLE MAPS y agrega el primero |
| `-scrollBottom YES` / `-scrollFavorites YES` / `-favDrinks YES` | Baja hasta las reseñas o el historial, o hasta FAVORITOS (en Bebidas) |
| `-screen inbox` (`-folder strangers`) / `chat` (`-conversation 1\|2\|3`, `-typing YES`) / `chatInfo` / `newConversation` / `share` | v7: Mensajes, un chat (direct con "Visto", grupo o de Desconocidos), info del grupo, nuevo mensaje y la hoja "Enviar a…" |
| `-screen storyViewer\|storyOwn\|storyViewers\|storyCamera\|storyEditor\|storyArchive` / `-myStory YES` | v7: visor de stories (de otra persona o la tuya con "Visto por"), lista de quién la vio, cámara, editor, archivo; tu story en el rail |
| `-biometry faceID\|touchID\|none` / `-lockIdle YES` / `-lockFail YES` / `-faceIDOn YES` | Finge la biometría; `lock` sin pedir Face ID o fallando; interruptor encendido en Editar |

## Navegación y CarPlay

"Ir" en un lugar o el botón del coche en Mapa abren la navegación: cafeterías y cervecerías que aparecen conforme avanzas y ruta giro por giro con voz, en el iPhone y en CarPlay. Usa solo `GET /v1/cafes/map`, sin sesión. En CarPlay no va nada social: Apple lo prohíbe.

- `Route/RoutePlan.swift`: avance sobre la ruta, vueltas, desvíos y cuándo hablar (sin red ni pantalla, con pruebas).
- `Route/Navigator.swift`: el estado único que comparten el iPhone y CarPlay.
- `Route/CarController.swift`: plantillas de CarPlay. `Route/MapController.swift`: el mapa de las dos pantallas. `Route/RouteScreen.swift`: iPhone.
- `com.apple.developer.carplay-maps` lo tiene que aprobar Apple en [developer.apple.com/carplay](https://developer.apple.com/carplay). Mientras tanto solo está en `SpotMyBrewCarPlay.entitlements`, que usa el simulador (I/O › External Displays › CarPlay); en un iPhone la navegación funciona, pero la app no sale en CarPlay.

## A TestFlight

1. En App Store Connect crea la app con el bundle `com.spotmybrew.app`.
2. En Xcode: Product › Archive › Distribute App › TestFlight.
