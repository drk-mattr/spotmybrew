# SpotMyBrew — ficha de Google Play (Android)

Package `com.spotmybrew.app`. Las versiones van a la par de iOS (misma `versionName`; `versionCode` +1 en cada build).
Gráficos en `store/android/` (ícono 512, feature graphic y capturas).

## Android 1.7.0

`versionName` 1.7.0 · `versionCode` 13.

### Notas de la versión

**es-419 / es-MX:**

```
• Edita tus comentarios y calificaciones: estrellas, fotos, bebida y nota.
• Sube hasta 6 fotos en cada calificación y elige la portada.
• Traduce comentarios y notas que están en otro idioma.
• Borra avisos, uno por uno o todos.
• Toca la foto de un perfil para verla en grande.
```

**en-US:**

```
• Edit your comments and ratings: stars, photos, drink and note.
• Add up to 6 photos to each rating and pick the cover.
• Translate comments and notes written in another language.
• Delete notifications, one by one or all at once.
• Tap a profile photo to see it full size.
```

Seguridad de los datos: "Traducir" usa ML Kit de Google en el teléfono. El texto no sale del teléfono, pero ML Kit
manda a Google datos de diagnóstico y uso; revisa la sección "Data safety" antes de publicar
(https://developers.google.com/ml-kit/android-data-disclosure).

## Android 1.5.1 (historial)

`versionName` 1.5.1 · `versionCode` 12 (el 11 se subió como borrador; el 12 explica mejor la ubicación en segundo plano).

### Notas de la versión

**es-419 / es-MX:**

```
• Los links de lugares y calificaciones que compartes ahora abren directo en la app.
• Links para compartir más cortos, ideales para WhatsApp.
• Mejoras y correcciones.
```

**en-US:**

```
• Links to places and ratings you share now open right in the app.
• Shorter share links, perfect for WhatsApp.
• Improvements and fixes.
```

## Android 1.5.0 (historial)

`versionName` 1.5.0 · `versionCode` 10.

### Notas de la versión

**es-419 / es-MX:**

```
• Perfil renovado: más limpio, con pestañas Posts, Fotos y Favoritos, y tus reposts claramente marcados.
• Destacadas: tus mejores stories se quedan en tu perfil después de las 24 h.
• Sugerencias para ti: descubre gente a quien seguir en Inicio y en Buscar personas.
• Invita a tus amigos con tu link; cuando se unen te siguen y te avisamos. Los links de perfiles e invitaciones abren directo en la app.
• Lugares cerca de ti (opcional, apagado por defecto): te avisamos cuando pases cerca de tus favoritos, de donde calificaron tus amigos o de lo mejor de la zona. Máximo 1 aviso al día.
• Cuenta privada, solicitudes para seguirte y cuentas bloqueadas en Configuración › Privacidad.
• Toca otra vez la pestaña activa para volver arriba.
```

**en-US:**

```
• Redesigned profile: cleaner, with Posts, Photos and Favorites tabs, and your reposts clearly marked.
• Highlights: keep your best stories on your profile after the 24 h.
• Suggested for you: find people to follow on Home and in Search people.
• Invite your friends with your link; when they join, they follow you and we let you know. Profile and invite links open right in the app.
• Places near you (optional, off by default): we'll let you know when you pass near your favorites, places your friends rated or the best spots around. At most 1 alert a day.
• Private account, follow requests and blocked accounts in Settings › Privacy.
• Tap the active tab again to jump back to the top.
```

### Data safety (Play Console › App content › Data safety)

Todo se cifra en tránsito (HTTPS). El usuario puede pedir borrar su cuenta y datos (Configuración › Cuenta › Eliminar mi cuenta, y https://spotmybrew.com/soporte). No hay anuncios ni se comparte con terceros; no se usa para tracking.

| Tipo de dato | ¿Se recolecta? | Para qué | Notas |
| --- | --- | --- | --- |
| Ubicación aproximada | Sí, opcional | Funcionalidad de la app | Lugares y feed cercanos, sugerencias de gente cerca. "Lugares cerca de ti" manda una ubicación redondeada a ~1 km para bajar la lista de lugares y **no se guarda**. |
| Ubicación precisa | Sí, opcional | Funcionalidad de la app | Al agregar un lugar (hay que estar ahí; se guardan las coordenadas del lugar). **En segundo plano** solo si prendes "Lugares cerca de ti" (apagado por defecto): geofences de Google Play services alrededor de hasta 19 lugares; la decisión se toma en el teléfono y no se manda la ubicación al servidor. |
| Correo electrónico | Sí | Cuenta | Para entrar con código. |
| Nombre (visible) y @usuario | Sí | Funcionalidad de la app | Perfil público (o privado si activas "Cuenta privada"). |
| Fotos y videos | Sí, opcional | Funcionalidad de la app | Fotos de calificaciones; fotos y videos del chat y de stories/destacadas. |
| Mensajes (in-app) | Sí | Funcionalidad de la app | Chat 1 a 1 y en grupo. |
| Otro contenido del usuario | Sí | Funcionalidad de la app | Calificaciones, notas, comentarios, texto de stories. |
| Interacciones en la app | Sí | Funcionalidad de la app | Seguir, likes, quién vio tus stories, a quién bloqueaste. |
| Identificadores del dispositivo | Sí (token de push) | Notificaciones | Token de Firebase Cloud Messaging para mandar avisos; se borra al cerrar sesión. El registro de envíos se borra a los 90 días. |
| Crash logs / diagnóstico | No | — | — |

**Permisos que pide la app** (todos al usarlos, ninguno al abrir):
- `ACCESS_FINE/COARSE_LOCATION`: cercanos y agregar lugar.
- `ACCESS_BACKGROUND_LOCATION`: solo al prender "Lugares cerca de ti" (con explicación previa). Play pide la
  declaración de ubicación en segundo plano: *"SpotMyBrew usa la ubicación en segundo plano solo si el usuario
  activa 'Lugares cerca de ti' en Configuración, para avisarle cuando pasa cerca (≈150 m) de sus lugares favoritos,
  de donde calificaron sus amigos o de lugares bien calificados. Está apagado por defecto y se apaga en cualquier
  momento."* Hay que subir un video corto mostrando el interruptor y el diálogo.
- `POST_NOTIFICATIONS`: avisos push y de lugares cerca.
- `CAMERA`, `RECORD_AUDIO`: fotos/videos (el micrófono es opcional).
- `RECEIVE_BOOT_COMPLETED`: volver a registrar las geofences después de reiniciar (solo con "Lugares cerca de ti" prendido).

### Antes de subir

- [ ] Llave de subida (keystore) y `signingConfig` de release (no en git).
- [ ] `assetlinks.json` en la web con la huella SHA-256 de la llave de **firma de la app** de Play (ver `android/README.md`).
- [ ] `google-services.json` para push (opcional; sin él el push queda apagado).
- [ ] Declaración de ubicación en segundo plano y video.
