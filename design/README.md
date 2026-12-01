# Diseño de SpotMyBrew — V2 "Night Roast"

Esta es la referencia visual que deben seguir la web (`web/`), iOS (`ios/`) y Android (`android/`).
Los mockups de `v2-night-roast/` son HTML de un editor de diseño: el markup y los estilos inline son la especificación (colores, tamaños, espaciados, textos). No se ven igual abiertos directo en el navegador porque usan etiquetas del editor (`<x-dc>`, `<sc-for>`); léelos como spec.

## Las 8 pantallas

| # | Mockup | Web | iOS | Android | Qué es |
| --- | --- | --- | --- | --- | --- |
| 1 | `1-entrar.html` | `/entrar` | `LoginView` | `LoginScreen` | Email → código de 6 dígitos → @usuario la primera vez. Hero con latte art arriba a la derecha. |
| 2 | `2-inicio.html` | `/inicio` | `FeedView` | `FeedScreen` | "Hola, Rafa / ¿Qué café hoy?", toggle Amigos/Tijuana, tarjetas grandes con foto y badge naranja de calificación. |
| 3 | `3-donde.html` | `/calificar` | `WhereView` | `WhereScreen` | Paso 1 de 2. Buscador, mini mapa ilustrado, la cafetería más cercana como tarjeta naranja, lista y "¿No está? Agrégala". |
| 4 | `4-estrellas.html` | `/calificar/estrellas` | `RateView` | `RateScreen` | Paso 2 de 2. Número gigante amarillo (96 px) + palabra (Nel, Meh, Está bien, Muy bueno, ¡Brutal!), 5 estrellas en cuadros, chips de bebida, botones Foto y Nota, "Publicar calificación". |
| 5 | `5-listo.html` | `/calificar/listo` | `DoneView` | `DoneScreen` | Pantalla completa naranja, "¡Listo!" enorme, sello "#12 cafeterías", tarjeta oscura con el promedio. |
| 6 | `6-cafeteria.html` | `/cafeterias/[id]` | `CafeView` | `CafeScreen` | Foto hero de 300 px, chip "#2 EN TIJUANA", 4.6 grande, "Calificar aquí" + "Ir", "Lo que dice la gente". |
| 7 | `7-explorar.html` | `/explorar` | `ExploreView` | `ExploreScreen` | "Lo mejor de TJ", toggle Top Tijuana/Cerca de ti, el #1 como tarjeta con foto, el resto en filas numeradas. |
| 8 | `8-perfil.html` | `/perfil`, `/u/[username]` | `ProfileView` | `ProfileScreen` | Avatar naranja, "9 cafeterías descubiertas" grande, check-ins/siguiendo/seguidores, historial. |

Flujo feliz: Calificar → tocar la cafetería → tocar las estrellas → Publicar. Son 4 taps.

## Tokens

| Token | Valor | Uso |
| --- | --- | --- |
| Fondo | `#120E0B` | Fondo de todas las pantallas |
| Tarjeta | `#1E1814` | Tarjetas, filas, barra de navegación, inputs |
| Foto placeholder | `#2B1C12` | Mientras no hay foto |
| Línea | `#3A2F27` | Bordes de inputs y barra |
| Texto | `#F6EBDD` | Texto principal |
| Texto secundario | `#B5A595` | Metadatos, etiquetas |
| Acento | `#FF6A2B` | Botón principal, tab activa, tarjeta destacada |
| Texto sobre acento | `#120E0B` | Siempre oscuro sobre naranja |
| Estrellas | `#FFC53D` | Calificaciones y números de rating |
| Estrella apagada | `#4A3D33` | |

- Títulos: **Bricolage Grotesque 800**, letter-spacing −0.03 a −0.05 em, line-height ~0.95.
- Cuerpo: **Inter** 400–700.
- Radios: tarjetas 24–32 px, filas 20 px, botones en píldora (altura 56–60 px).
- Barra de navegación flotante: píldora de 72 px, a 16 px de los bordes y 24 px del fondo. Inicio, Explorar, botón naranja circular de 56 px para Calificar y Perfil.
- Áreas táctiles de mínimo 44 px. Texto con contraste AA sobre el fondo oscuro.

## Fotos

Las fotos son placeholders `[FOTO: nombre.jpg]`. Cuando lleguen las imágenes reales van con estos nombres:
`hero-latte.jpg`, `feed-latte.jpg`, `feed-coldbrew.jpg`, `listo-cup.jpg`, `cafe-tostador-norte.jpg`, `cafe-la-mesa.jpg`, `cafe-barra-664.jpg`, `cafe-grano-fino.jpg`, `cafe-checkin-1.jpg`, `avatar-ana.jpg`, `avatar-luis.jpg`, `avatar-misa.jpg`, `avatar-rafa.jpg`, `texture-beans.jpg`.

Los nombres de cafeterías y usuarios en los mockups son de ejemplo; en la app salen del API.
