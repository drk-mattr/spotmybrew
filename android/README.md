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
| `ui/` | Tema, navegación con barra inferior, formato |
| `ui/components/` | Estrellas, selector de estrellas con medias, tarjetas, filas, badges de tipo, cuadrícula y visor de fotos, mapa con pin (`PinMap`) |
| `ui/screens/` | Entrar, Inicio, ¿Dónde estás?, Estrellas, Listo, Lugar, Explorar, Perfil, Buscar lugar o bebida y Agregar lugar |

## Café y cerveza

- Cada lugar trae `kind` (`coffee` | `beer`); un valor desconocido o ausente se lee como café (`coerceInputValues`).
- Explorar filtra con los chips Todo · Café · Cerveza. "Todo" junta los dos rankings por `score` (el API rankea por tipo).
- Al calificar: chips por tipo, el menú del lugar (`GET /v1/cafes/:id/drinks`) y "Otro" con autocompletar (`GET /v1/drinks/suggest`).
- Buscar lugar o bebida: `GET /v1/drinks/search` (con ubicación si ya hay permiso) más lugares por nombre.
- Agregar lugar solo con permiso de ubicación; el pin se arrastra hasta 150 m y se manda `user_lat`/`user_lng`.
  El mapa usa tiles raster de OpenStreetMap con Coil (sin API key ni dependencias nuevas), invertidos con un `ColorMatrix`
  para que se vean Night Roast, con atribución y `User-Agent` propio como pide la política de tiles de OSM.
- Fotos: galería (Photo Picker) o cámara (`TakePicture` + `FileProvider`, sin permiso de cámara), reducidas antes de subir.

## A Play Console (internal testing)

1. Genera tu keystore de subida y configúralo en `app/build.gradle.kts` (no lo subas al repo).
2. `./gradlew bundleRelease` y sube el `.aab` al track de internal testing.
