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
| `Core/` | `APIClient` (/v1, bearer token en Keychain, subida directa de fotos), modelos, ubicación, formato y tema |
| `Components/` | Estrellas, selector de estrellas con medias, tarjetas, filas |
| `Views/` | Las 8 pantallas: Entrar, Inicio, ¿Dónde estás?, Estrellas, Listo, Cafetería, Explorar y Perfil |
| `Resources/Fonts/` | Bricolage Grotesque e Inter (OFL), cortes estáticos instanciados de las variables de Google Fonts |

El diseño sigue `design/` (V2 "Night Roast"). Los mockups miden desde una pantalla de 844 pt; `Theme.top(_:)` convierte esas distancias a "debajo del área segura".

## Ver pantallas sin backend (solo Debug)

```bash
xcrun simctl launch booted com.spotmybrew.app -mock YES -screen cafe
```

Pantallas: `login`, `feed`, `explore`, `profile`, `where`, `rate` (`-rating 4` para preseleccionar), `done`, `cafe`. Los datos de ejemplo viven en `App/DebugLaunch.swift`, que no se compila en Release.

## A TestFlight

1. En App Store Connect crea la app con el bundle `com.spotmybrew.app`.
2. En Xcode: Product › Archive › Distribute App › TestFlight.
