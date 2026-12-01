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
| `data/` | `ApiClient` (Retrofit + kotlinx.serialization, bearer token, subida directa de fotos), modelos, `TokenStore` (token cifrado con Android Keystore), ubicación |
| `ui/` | Tema, navegación con barra inferior, formato |
| `ui/components/` | Estrellas, selector de estrellas con medias, tarjetas, filas |
| `ui/screens/` | Las 8 pantallas: Entrar, Inicio, ¿Dónde estás?, Estrellas, Listo, Cafetería, Explorar y Perfil |

## A Play Console (internal testing)

1. Genera tu keystore de subida y configúralo en `app/build.gradle.kts` (no lo subas al repo).
2. `./gradlew bundleRelease` y sube el `.aab` al track de internal testing.
