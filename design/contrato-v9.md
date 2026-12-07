# SpotMyBrew — contrato v9 (avisos de lugares cerca)

JSON snake_case, errores como hoy, textos es/en en las tres capas. Solo se agrega: las apps viejas siguen igual.

## 0. Decisiones del dueño (2026-12-07)
- Entra en **1.5.0** (aún no se sube): build nuevo encima del que haya en `ios/project.yml`.
- Avisos cuando pasas cerca de: **tus favoritos**, **lugares donde calificaron tus amigos**, **los mejor calificados cerca que no has calificado**, y **recordar calificar** si te quedas en un lugar.
- Máximo **1 aviso de cercanía al día** y no repetir el mismo lugar en **7 días**.
- **Apagado por defecto.** Interruptor en Configuración → Notificaciones → "Lugares cerca de ti"; al prenderlo se pide ubicación **"Siempre"**. Si el usuario no da "Siempre", el interruptor se queda apagado y se explica cómo darlo en Ajustes.
- Solo iOS (Android en pausa; la web no aplica).

## 1. Cómo funciona (sin rastrear al usuario)
- Todo se decide **en el teléfono** con monitoreo de regiones de iOS (`CLMonitor` en iOS 17+, o `CLLocationManager.startMonitoring(for:)` según el deployment target). iOS permite 20 regiones: 19 lugares + 1 región grande alrededor de ti para refrescar la lista cuando te mueves.
- El aviso es **notificación local** (no push del server). El server no guarda tu ubicación.
- Refrescar la lista: al prender, al salir de la región grande (radio 3 km) y como mucho cada 6 h al abrir la app → `GET /v1/nearby/watchlist` con lat/lng **redondeadas a ~1 km** (2 decimales).

## 2. API
`GET /v1/nearby/watchlist?lat=&lng=` (auth) → 
```json
{ "refresh_radius_m": 3000,
  "places": [ { "cafe": { "id", "name", "kind", "lat", "lng", "rating", "city_name" },
                "reason": "favorite" | "friend" | "top",
                "friend": user | null, "friend_checkin_at": iso8601 | null,
                "radius_m": 150 } ] }
```
- Máx 19, sin repetir lugar (gana la razón de más peso: favorite > friend > top).
- `favorite`: tus lugares favoritos a ≤ 10 km.
- `friend`: lugares donde alguien que sigues calificó en los últimos 14 días, a ≤ 10 km (el más reciente; `friend` = ese usuario).
- `top`: rating ≥ 4.3 con ≥ 3 calificaciones, a ≤ 5 km, que tú no has calificado.
- Excluye bloqueos (ambos sentidos), baneados y lugares borrados. No guarda lat/lng ni las loguea.
- `push_settings` acepta la llave `nearby` (default **false**) para que la preferencia se sincronice entre dispositivos; sale en `GET /v1/me` como las demás.
- Tests: forma, límites, exclusiones, orden de razones, 401 sin sesión, 422 sin lat/lng.

## 3. iOS
- Interruptor "Lugares cerca de ti" en Configuración → Notificaciones (descripción: "Te avisamos cuando pases cerca de tus favoritos, de donde calificaron tus amigos o de lo mejor de la zona. Máximo 1 aviso al día."). Al prender: pedir "Siempre" (primero "Mientras se usa" si hace falta, luego "Siempre"), y permiso de notificaciones si no lo tiene.
- Al entrar a la región de un lugar (radio 150 m):
  - Si no se ha mandado aviso de cercanía hoy y ese lugar no avisó en 7 días → notificación local:
    - favorite: "Estás cerca de {lugar} ⭐ {rating}. ¿Pasas por uno?"
    - friend: "@{amigo} calificó {lugar} aquí cerca {hace X días}"
    - top: "{lugar} está a unos pasos ⭐ {rating}. Todavía no lo calificas"
  - **Recordar calificar**: al entrar a cualquier región de la lista, programar una notificación local a los 15 min ("¿Sigues en {lugar}? Califica lo que pediste"); cancelarla si sales antes. Cuenta aparte (máx 1 al día), y nunca dos avisos del mismo lugar el mismo día.
- Tocar el aviso abre la ficha del lugar (recordar calificar abre "Calificar" con el lugar ya puesto).
- Guardar los límites (último aviso por día, por lugar) en UserDefaults.
- Al apagar el interruptor o cerrar sesión: dejar de monitorear todas las regiones.
- Info.plist: `NSLocationAlwaysAndWhenInUseUsageDescription` (es/en en InfoPlist.xcstrings): "SpotMyBrew usa tu ubicación, aunque la app esté cerrada, solo para avisarte cuando pases cerca de lugares que te pueden gustar. Tu ubicación no se guarda." No hace falta `UIBackgroundModes location` para regiones.
- Modo de ejemplo/tests: lógica de límites y de elegir el texto con pruebas unitarias.
- `store/app-store.md`: agregar a lo nuevo de 1.5.0 y a las notas del revisor (por qué se pide "Siempre", que es opcional y apagado por defecto, cómo probarlo).

## 4. Web (privacidad)
`/privacidad`: sección de ubicación agrega: en iOS, si prendes "Lugares cerca de ti", la app usa tu ubicación en segundo plano **en el teléfono** para avisarte; al servidor solo llega una ubicación aproximada (~1 km) para bajar la lista de lugares, y no se guarda. Se apaga en Configuración. `/configuracion` web no muestra este interruptor (es del móvil), pero no debe romperse si `nearby` viene en `push_settings`.

## Notas del API

- `GET /v1/nearby/watchlist?lat=&lng=` (sesión; 401 sin ella). `lat`/`lng` faltantes, no numéricos o fuera de rango → **422** `{ "error": "lat y lng son obligatorios" }` (es/en). Rate limit 30/min por usuario (429 como en el resto). Sin caché: se calcula en cada llamada.
- Respuesta exacta:
  ```json
  { "refresh_radius_m": 3000,
    "places": [
      { "cafe": { "id": 12, "name": "Tostador Norte", "kind": "coffee", "lat": 32.5149, "lng": -117.0382, "rating": 4.5, "city_name": "Tijuana" },
        "reason": "friend",
        "friend": { "id": 7, "username": "beto", "display_name": "Beto", "avatar_url": null },
        "friend_checkin_at": "2026-12-06T18:20:00Z",
        "radius_m": 150 },
      { "cafe": { "id": 30, "name": "Cartel", "kind": "coffee", "lat": 32.52, "lng": -117.03, "rating": 4.8, "city_name": "Tijuana" },
        "reason": "favorite", "friend": null, "friend_checkin_at": null, "radius_m": 150 } ] }
  ```
  - `cafe.rating` = `rating_avg` del lugar (puede ser `null` en un favorito sin calificaciones). `city_name` puede ser `null`.
  - `friend` = **user corto** `{ id, username, display_name, avatar_url }` (el mismo de un check-in), no el user json completo. Solo en `reason: "friend"`; en las otras, `friend` y `friend_checkin_at` son `null` (las llaves siempre vienen).
  - `radius_m` siempre 150 y `refresh_radius_m` siempre 3000 (por si después cambian, usar los del server).
- Orden: primero todos los `favorite`, luego `friend`, luego `top`; **dentro de cada razón, el más cercano primero** (para que con el tope de 19 queden los más cercanos). Cada lugar sale una vez con la razón de más peso. Máx 19.
- `favorite`: solo favoritos de **lugar** (los favoritos de bebida no cuentan) a ≤ 10 km.
- `friend`: gente que **tú sigues** (no hace falta follow mutuo), calificación en los últimos 14 días, lugar a ≤ 10 km; si varios calificaron ahí, sale el más reciente.
- `top`: `rating_avg ≥ 4.3` y `checkins_count ≥ 3` (cuentan solo usuarios no suspendidos), a ≤ 5 km, y que tú no hayas calificado nunca.
- Exclusiones: en `friend` no cuentan usuarios con bloqueo en cualquier dirección ni suspendidos. Los lugares borrados ya no existen (se borran de verdad), así que no salen.
- Privacidad: lat/lng solo se usan para armar la respuesta; no se guardan. `lat` y `lng` (llaves exactas) se agregaron a `filter_parameters`, así que salen `[FILTERED]` en los logs de **todas** las rutas (también en la línea "Started GET …?lat=[FILTERED]"). Los clientes igual deben mandar 2 decimales.
- **Setting**: `push.nearby` en `GET/PATCH /v1/me/settings` (como las demás llaves de `push`; **no** sale en `GET /v1/me`, ahí tampoco salen las otras). Default **`false`** (las demás siguen en `true`). `PATCH /v1/me/settings { "push": { "nearby": true } }`. El server no manda ningún push con esa llave: solo la guarda para sincronizar entre dispositivos.
- Web `/configuracion`: no muestra `nearby` (pinta solo su lista fija de kinds) y no se rompe si viene. `/privacidad` actualizada (ubicación, resumen y notificaciones).
- Sin migraciones (`push_settings` ya es jsonb).
