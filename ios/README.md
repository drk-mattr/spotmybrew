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
| `Core/` | `APIClient` (/v1, bearer token en Keychain, subida directa de fotos a R2 con progreso), modelos, `PlaceKind` (café/cerveza), `Geo` (distancias y el pin de 150 m), ubicación, formato y tema |
| `Components/` | Estrellas, selector de estrellas con medias, tarjetas, filas |
| `Views/` | Entrar, Inicio, ¿Dónde estás?, Agrega un lugar, Estrellas (con bebidas y foto), Listo, Lugar, Explorar, Buscar lugar o bebida, Perfil y el visor de fotos |
| `Resources/Fonts/` | Bricolage Grotesque e Inter (OFL), cortes estáticos instanciados de las variables de Google Fonts |

El diseño sigue `design/` (V2 "Night Roast"). Los mockups miden desde una pantalla de 844 pt; `Theme.top(_:)` convierte esas distancias a "debajo del área segura".

## Ver pantallas sin backend (solo Debug)

```bash
xcrun simctl launch booted com.spotmybrew.app -mock YES -screen cafe
```

Pantallas: `login`, `feed`, `explore`, `profile`, `where`, `addplace`, `rate`, `done`, `cafe`, `search`. Los datos de ejemplo (cafeterías, cervecerías, bebidas y fotos dibujadas) viven en `App/DebugLaunch.swift`, que no se compila en Release.

| Argumento | Qué hace |
| --- | --- |
| `-kind beer` | `rate`, `cafe` y `done` usan una cervecería; Explorar abre en Cerveza |
| `-rating 4` | Preselecciona estrellas en `rate` |
| `-photo YES` / `-autopublish YES` / `-uploadFail YES` | Foto elegida, publicar solo y hacer fallar la subida (para ver Reintentar) |
| `-q latte` | Llena la búsqueda |
| `-location denied\|undetermined` | Finge el permiso de ubicación (`addplace`) |
| `-placeName "Lejos"` | Llena el nombre en `addplace`; con "Lejos" el alta responde el 422 del API |
| `-viewer YES` | Abre el visor de fotos en `cafe` o `profile` |

## A TestFlight

1. En App Store Connect crea la app con el bundle `com.spotmybrew.app`.
2. En Xcode: Product › Archive › Distribute App › TestFlight.
