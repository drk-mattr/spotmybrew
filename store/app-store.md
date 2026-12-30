# SpotMyBrew — ficha de App Store (iOS 1.5.1)

Todo lo que pide App Store Connect, campo por campo. Los límites de caracteres ya están revisados.
Las imágenes viven en `store/ios/` (capturas, header) y el ícono va dentro del build.

---

## App Information (una vez por app)

| Campo | Valor |
| --- | --- |
| Name (30) | `SpotMyBrew` |
| Subtitle (30) — es-MX | `Café y cerveza en Tijuana` |
| Subtitle (30) — en-US | `Coffee & craft beer in TJ` |
| Primary language | Spanish (Mexico) — agrega English (U.S.) como segunda localización |
| Bundle ID | `com.spotmybrew.app` |
| SKU | `spotmybrew-ios` |
| Primary category | Food & Drink |
| Secondary category | Social Networking |
| Content rights | No contiene, muestra ni accede a contenido de terceros con derechos (los mapas son de Apple/OpenStreetMap con atribución) |
| Age rating | Ver sección "Age Rating" abajo → resultado 18+ |

## Pricing and Availability

- Price: Free (USD 0)
- Availability: México y Estados Unidos (puedes abrir todos los países; el contenido hoy es de Tijuana)

---

## Product Page — Spanish (Mexico)

**Promotional Text (170)** — se puede cambiar sin mandar a revisión:

```
Ya puedes buscar bebidas: escribe "Honey Cinnamon Latte" o "IPA" y descubre dónde la sirven en Tijuana y qué tan buena está. Califica, sube tu foto y sigue a tus amigos.
```

**Description (4000):**

```
SpotMyBrew es la red social del café y la cerveza artesanal en Tijuana. Califica lo que te tomas, descubre los mejores lugares de la ciudad y ve qué toman tus amigos.

CALIFICA EN 4 TAPS
Abre la app, elige dónde estás, toca las estrellas y publica. Se vale media estrella. Agrega qué tomaste, una foto y una nota si quieres.

BUSCA BEBIDAS, NO SOLO LUGARES
¿Se te antojó un Honey Cinnamon Latte, un cold brew o una IPA? Búscala y ve en qué lugares la sirven, con la calificación de esa bebida en cada uno y qué tan lejos te queda.

LO MEJOR DE TJ
Rankings de café y de cerveza que no se dejan engañar: un lugar con una sola calificación de 5 no le gana a uno con muchas de 4.6. Filtra por café, cerveza o todo.

TUS AMIGOS, LO QUE TOMAN
Sigue a otras personas. En Inicio, "Para ti" junta lo de tus amigos, lo que repostean y lo que se toma cerca de ti. Comenta, repostea y recibe avisos cuando te sigan, den like o comenten.

FOTOS DE LO QUE TE TOMAS
Cada lugar tiene su galería y su menú de bebidas con calificaciones de la comunidad.

¿NO ESTÁ? AGRÉGALO
Si el lugar no aparece, dalo de alta ahí mismo. Te pedimos tu ubicación para confirmar que estás ahí y que el mapa sea confiable.

SIN CONTRASEÑAS
Entras con tu correo y un código de 6 dígitos.

SpotMyBrew es para mayores de 18 años. Toma con moderación.
```

**Keywords (100)** — separadas por coma, sin espacios, sin repetir palabras del nombre/subtítulo:

```
cafeteria,cerveceria,artesanal,latte,ipa,coldbrew,calificar,reseñas,tj,bc,brew,cafes,bar,mapa,amigos
```

**Support URL:** `https://spotmybrew.com/soporte`
**Marketing URL:** `https://spotmybrew.com`
**Privacy Policy URL:** `https://spotmybrew.com/privacidad`

## Product Page — English (U.S.)

**Promotional Text (170):**

```
Now you can search drinks: type "Honey Cinnamon Latte" or "IPA" and find where they serve it in Tijuana and how good it is there. Rate it, add a photo, follow friends.
```

**Description (4000):**

```
SpotMyBrew is the brew social network for coffee and craft beer in Tijuana. Rate what you drink, discover the best places in town and see what your friends are having.

RATE IN 4 TAPS
Open the app, pick where you are, tap the stars and post. Half stars welcome. Add what you had, a photo and a note if you like.

SEARCH DRINKS, NOT JUST PLACES
Craving a Honey Cinnamon Latte, a cold brew or an IPA? Search it and see which places serve it, that drink's rating at each one and how far away it is.

THE BEST OF TJ
Coffee and beer rankings that can't be gamed: a place with a single 5-star rating doesn't beat one with lots of 4.6s. Filter by coffee, beer or both.

YOUR FRIENDS, THEIR DRINKS
Follow people. On Home, "For you" brings together your friends' ratings, what they repost and what's being rated near you. Comment, repost and get notified when someone follows you, likes or comments.

PHOTOS OF WHAT YOU DRINK
Every place has a photo gallery and a drinks menu with community ratings.

NOT ON THE MAP? ADD IT
If a place is missing, add it on the spot. We ask for your location to confirm you're there and keep the map trustworthy.

NO PASSWORDS
Sign in with your email and a 6-digit code.

SpotMyBrew is for adults 18+. Please drink responsibly.
```

**Keywords (100):**

```
coffee,cafe,brewery,craft,beer,latte,ipa,cold,brew,rating,reviews,tijuana,tj,bar,map,friends,drinks
```

**Support URL:** `https://spotmybrew.com/soporte` · **Marketing URL:** `https://spotmybrew.com` · **Privacy Policy URL:** `https://spotmybrew.com/privacidad`

---

## Media

- **Header asset:** `store/ios/header-3840x1646.png` (o `header-5244x2950.png`).
- **iPhone 6.9" (obligatorio):** `store/ios/screenshots/6.9/*.png` (1320×2868), sube en orden 01 → 07.
- **iPhone 6.7":** opcional; App Store reusa las de 6.9". Si te las pide: `store/ios/screenshots/6.7/`.
- **iPad:** no aplica (la app es solo iPhone).
- **App Preview (video):** opcional, no lo subimos en 1.0.

## What's New in This Version (1.7.0)

Build **1.7.0 (21)**. El API de esta versión tiene que estar en producción antes de subirla.

**Spanish (Mexico):**

```
• Navega dentro de la app: toca "Ir" en un lugar o el coche en Mapa para ver la ruta con voz.
• Edita tus comentarios y calificaciones: estrellas, fotos, bebida y nota.
• Sube hasta 6 fotos en cada calificación y elige la portada.
• Traduce comentarios y notas que están en otro idioma.
• Borra avisos, uno por uno o todos.
• Toca la foto de un perfil para verla en grande.
• El botón "Listo" ya no queda debajo del notch al elegir una foto del carrete.
```

**English (U.S.):**

```
• Navigate inside the app: tap "Go" on a place or the car on the Map for directions with voice.
• Edit your comments and ratings: stars, photos, drink and note.
• Add up to 6 photos to each rating and pick the cover.
• Translate comments and notes written in another language.
• Delete notifications, one by one or all at once.
• Tap a profile photo to see it full size.
• The "Done" button no longer hides under the notch when you pick a photo from your library.
```

## What's New — 1.5.1 (historial)

Build **1.5.1 (18)**.

**Spanish (Mexico):**

```
• Los links de lugares y calificaciones que compartes ahora abren directo en la app.
• Links para compartir más cortos, ideales para WhatsApp.
• Mejoras y correcciones.
```

**English (U.S.):**

```
• Links to places and ratings you share now open right in the app.
• Shorter share links, perfect for WhatsApp.
• Improvements and fixes.
```

## What's New — 1.5.0 (historial)

**Spanish (Mexico):**

```
• Destacadas: junta tus mejores stories en tu perfil y que se queden ahí después de las 24 h. Crea una con "+ Nueva" en tu perfil o con "Destacar" desde tu story o tu Archivo.
• Sugerencias para ti: descubre gente a quien seguir (amigos de tus amigos, gente que califica donde tú y de cerca) en Inicio y en Buscar personas.
• Invita a tus amigos: comparte tu link desde tu perfil. Cuando se unen te siguen y te avisamos.
• Los links de perfiles e invitaciones ahora abren directo en la app.
• Perfil renovado: más limpio y ordenado, con pestañas Posts, Fotos y Favoritos, y tus reposts claramente marcados.
• Lugares cerca de ti (opcional): te avisamos cuando pases cerca de tus favoritos, de donde calificaron tus amigos o de lo mejor de la zona, y te recordamos calificar si te quedas. Máximo 1 aviso al día. Actívalo en Configuración › Notificaciones.
• Cuenta privada y cuentas bloqueadas: haz tu cuenta privada para que solo tus seguidores aprobados vean tus posts, fotos y stories, y revisa o desbloquea a quien bloqueaste en Configuración › Privacidad.
```

**English (U.S.):**

```
• Highlights: keep your best stories on your profile after the 24 h. Create one with "+ New" on your profile or with "Highlight" from your story or your Archive.
• Suggested for you: find people to follow (friends of friends, people who rate where you do and nearby) on Home and in Search people.
• Invite your friends: share your link from your profile. When they join, they follow you and we let you know.
• Profile and invite links now open right in the app.
• Redesigned profile: cleaner and better organized, with Posts, Photos and Favorites tabs, and your reposts clearly marked.
• Places near you (optional): we'll let you know when you pass near your favorites, places your friends rated or the best spots around, and remind you to rate if you stay. At most 1 alert a day. Turn it on in Settings › Notifications.
• Private account and blocked accounts: make your account private so only followers you approve see your posts, photos and stories, and review or unblock the people you blocked in Settings › Privacy.
```

## What's New — 1.4.0 (historial)

(1.3.0 no se publicó: todo sale en 1.4.0.)

**Spanish (Mexico):**

```
• Inicio nuevo: un solo feed "Para ti" con lo de tus amigos, lo que repostean y lo que se toma cerca de ti.
• Comentarios: comenta las calificaciones. Tú decides si se pueden comentar las tuyas (Configuración › Privacidad).
• Repost: comparte con tus seguidores la calificación de alguien más.
• Notificaciones push: te avisamos cuando te sigan, den like, comenten, reposteen o tus amigos califiquen algo. Elige cuáles en Configuración.
• La app ya está en español e inglés: cámbialo en Configuración › Idioma.
• Nueva pantalla de Configuración (el engrane en tu perfil).
• Filtros de foto: al calificar, ponle a tu foto Espresso, Latte, Cold Brew, Lager, Stout, Hazy o Roast, o ajusta brillo, contraste, calidez y saturación.
• Mensajes: chatea con cualquiera, uno a uno o en grupo, con fotos (con filtros), videos cortos y calificaciones. Lo de gente que no sigues llega a "Desconocidos".
• Envía una calificación por chat a tus amigos (o compártela fuera con un link).
• Stories: comparte una foto o un video corto que dura 24 h en Inicio y ve quién lo vio. Tus stories pasadas quedan en tu Archivo (solo tú lo ves).
```

**English (U.S.):**

```
• New Home: a single "For you" feed with your friends' ratings, what they repost and what's being rated near you.
• Comments: comment on ratings. You decide whether yours can be commented on (Settings › Privacy).
• Repost: share someone else's rating with your followers.
• Push notifications: we'll let you know when someone follows you, likes, comments, reposts or a friend rates something. Choose which ones in Settings.
• The app now speaks Spanish and English: switch in Settings › Language.
• New Settings screen (the gear on your profile).
• Photo filters: when you rate, give your photo Espresso, Latte, Cold Brew, Lager, Stout, Hazy or Roast, or adjust brightness, contrast, warmth and saturation.
• Messages: chat with anyone, one-on-one or in groups, with photos (with filters), short videos and ratings. Messages from people you don't follow land in "Requests".
• Send a rating to your friends by chat (or share it outside with a link).
• Stories: share a photo or short video that stays on Home for 24 h and see who viewed it. Your past stories stay in your Archive (only you can see it).
```

## Build

- Elige el build **1.5.0 (17)** que subiste desde Xcode (el más reciente).
- **Export compliance:** "None of the algorithms mentioned above" (ya va declarado `ITSAppUsesNonExemptEncryption = NO`).

## General App Information del version

- **Copyright:** `2026 SpotMyBrew`
- **Version:** `1.5.0`
- **Routing App Coverage File:** no aplica.

## App Review Information

- **Sign-in required:** Yes
- **User name:** el correo de revisión (ver abajo)
- **Password:** el código fijo de 6 dígitos (ver abajo)
- **Contact:** tu nombre, teléfono y correo
- **Notes** (pégalo tal cual, en inglés):

```
SpotMyBrew is a social app to rate coffee shops and craft-beer places in Tijuana, Mexico.

HOW TO SIGN IN (no passwords): enter the review email on the sign-in screen and tap "Entrar". This review account does not receive an email; type the 6-digit code provided in the "Password" field and you're in.

WHAT TO TRY
- Explorar: rankings of coffee and beer places (Todo / Café / Cerveza filters).
- "+" button: pick a place and rate it with stars, drink, photo and note.
- Search ("Buscar lugar o bebida"): try "latte".
- A place page: photos, drinks menu with ratings.
- Profile > Editar: change username, Privacy/Terms/Support links, and "Eliminar mi cuenta" (permanent account deletion).
- Photo filters (new in 1.4.0): tap "+", pick a place, then "Cámara" or "Galería" (Camera / Gallery). The filter editor opens: swipe the strip (Original, Espresso, Latte, Cold Brew, Lager, Stout, Hazy, Roast), or tap "Ajustes" (Adjust) for brightness, contrast, warmth and saturation sliders. Press and hold the photo to compare with the original, then "Listo" (Done). The uploaded photo already has the filter. The "Filtros" chip on the photo reopens the editor.
- Comments (on by default): open any rating in the feed and tap the comment bubble to comment. Turn off comments on your own ratings in Settings > Privacy.
- Repost: tap the repost arrows on someone else's rating; it shows on your followers' "For you" feed.
- Messages / chat (new in 1.4.0): tap the paper-plane icon at the top of Home ("Inicio"). Tabs "Mensajes" (Messages) and "Desconocidos" (Requests: people you don't follow; replying moves the chat to Messages). Tap the compose icon, search any user (e.g. "rafa", the owner's account, or any name in the feed), pick one for a direct chat or several to create a group (optional name). In a chat: send text, "+" for camera or library photos (with filters) and short videos (up to 60 s); long-press a message to copy, delete your own, or report someone else's. Tap the chat header for info: members, rename and group photo (admins), add/remove members (admins), mute, leave; in a direct chat, block or report the person. "Visto" (Seen) appears under your last message when it was read; "escribiendo…" (typing) shows in real time.
- Send a rating by chat: on any rating, tap the paper-plane icon (or "⋯" > "Enviar a…" / "Send to…"), choose recent chats or search people, add an optional note and send. The shared card opens the rating. "Compartir fuera" (Share outside) opens the iOS share sheet with the public link.
- Stories (new in 1.4.0): at the top of Home, tap your circle ("Tu story", with "+"). Tap the shutter for a photo or press and hold to record a video (up to 30 s), or pick from the library; photos go through the filter editor; add text, a place tag and a drink, then "Compartir story". Stories stay on Home for 24 h, then move to your private archive (Profile > clock icon "Archivo de stories"). Tap a circle to view: tap right/left to move, hold to pause, swipe down to close, reply (sends a direct message), "⋯" to report. On your own story, "Visto por N" (Seen by N) lists who viewed it and when; "⋯" deletes it.
- Highlights (new in 1.5.0): your stories can stay on your Profile after 24 h. First post a story (see Stories above). Then go to Profile: under your profile header, "DESTACADAS" (Highlights) shows a "+ Nueva" (+ New) circle. Tap it, select one or more of your stories (live or archived), tap "Siguiente" (Next), type a name, tap "Siguiente", choose the cover and tap "Crear destacada" (Create highlight). The new circle appears on your profile; tap it to watch it in the story viewer (other people can watch it too, but can't reply). Long-press a highlight circle > "Editar destacada" (Edit highlight) to rename it, change the cover, remove stories or delete it (the stories themselves are not deleted). You can also add a story from the story viewer ("⋯" > "Destacar" / Highlight) or from the Archive (long-press a story > "Destacar").
- Suggested people (new in 1.5.0): on Home, the "SUGERENCIAS PARA TI" (Suggested for you) carousel appears after the third card (at the top if the account follows fewer than 3 people); each card shows why it's suggested, a "Seguir" (Follow) button and an "x" to dismiss it. The same list appears in Profile > person icon (Search people) when the search box is empty, and "Ver todas" (See all) opens the full list. If the account follows nobody, Profile shows "Encuentra gente para seguir" (Find people to follow).
- Invite friends (new in 1.5.0): Profile > "Invitar" (Invite, next to "Editar perfil") opens the iOS share sheet with a link like https://spotmybrew.com/i/<username>. Opening that link on an iPhone with the app installed opens the inviter's profile; someone who signs up after opening it automatically follows the inviter, who gets a notification. Links to profiles (https://spotmybrew.com/u/<username>) also open in the app.
- Navigation (new in 1.7.0): Map tab > car button, or "Ir" (Go) on any place > pick the route > start. It gives turn-by-turn directions with voice to coffee shops and breweries. Background modes "location" and "audio" are used only while a route is active, so directions keep playing with the iPhone locked; both stop when the route ends. A safety notice is shown before first use.
- Editing, deleting and translating (new in 1.7.0): "⋯" on your own rating or comment > "Editar" (Edit). In Notifications, swipe left or tap "Borrar todos" (Delete all). "Traducir" (Translate) under a comment in another language uses Apple's on-device Translation.
- Places near you (new in 1.5.0, OPTIONAL and OFF by default): Profile > gear icon > Notifications > "Lugares cerca de ti" (Places near you). Turning it on asks for location "While Using" and then "Always", plus notification permission; if "Always" is not granted the switch stays off and the app explains how to allow it in iOS Settings. Why "Always": the app uses iOS region monitoring (no continuous GPS tracking, no background location mode) so it can send a local notification when you walk within ~150 m of one of your favorite places, a place a friend rated recently, or a top-rated place you haven't rated yet (at most 1 alert per day, never the same place twice in 7 days). If you stay 15 minutes it can remind you once a day to rate it ("¿Sigues en…?" / "Still at…?"); tapping the alert opens the place, tapping the reminder opens the rating screen with the place filled in. The server only receives an approximate location (rounded to ~1 km) to download the list of up to 19 places, and does not store it. Everything else is decided on the device. Turning the switch off (or signing out) stops all region monitoring. To try it: turn it on, allow "Always", then walk (or simulate a location) near a place you marked as favorite (heart on a place page). Everything else in the app works the same with this feature off.
- Private account and blocked accounts (new in 1.5.0): Profile > gear icon > Privacy > "Cuenta privada" (Private account). When it's on, people who don't follow you only see your profile header; "Seguir" (Follow) becomes a request ("Solicitado" / Requested, tap to cancel) that you approve or decline from Notifications > "Solicitudes (N)" (Requests). "Cuentas bloqueadas" (Blocked accounts) in the same section lists the people you blocked, with "Desbloquear" (Unblock). On someone else's profile, the "⋯" button offers Block/Unblock and Report.
- Settings: the gear icon on your Profile (Notifications, Privacy, Language, account).
- Language: Settings > Language switches the whole app between Español and English instantly (the first launch also asks).
- Push notifications: after signing in, a screen explains what we notify (follows, likes, comments, reposts, friends' ratings) before the iOS permission prompt; "Ahora no" / "Not now" skips it. Choose which ones in Settings > Notifications.
- Any check-in or profile "⋯" menu: Report content and Block user. Reports are reviewed within 24 hours; objectionable content is removed and the user banned (see Terms: https://spotmybrew.com/terminos).

PERMISSIONS
- Location (when in use): only to show nearby places and to verify you are at a place when adding a new one (must be within 300 m). Rating an existing place does not require location.
- Location (Always): only if the user turns on the optional "Places near you" switch (off by default), for iOS region monitoring of up to 19 nearby places. No continuous tracking; location is not stored.
- Camera / photos: only when you choose to attach a photo to a rating, a message or a story.
- Microphone: only to record sound in story and chat videos.
- Notifications: only after the explanation screen; the app works fully without them.

The app contains references to alcoholic beverages (craft beer); it is rated 18+ and the Terms require users to be of legal drinking age.
```

---

## Age Rating (cuestionario)

| Pregunta | Respuesta |
| --- | --- |
| Alcohol, Tobacco, or Drug Use or References | **Frequent / Intense** (calificar cervecerías y cervezas) |
| Contests | None |
| Gambling / Simulated Gambling | None |
| Horror/Fear, Profanity, Mature/Suggestive, Violence, Sexual content, Nudity | None |
| Medical/Treatment Information | None |
| User-Generated Content | **Yes** (calificaciones, notas, fotos, mensajes y stories; hay reportar y bloquear) |
| Messaging and Chat | **Yes** (chat 1 a 1 y en grupo desde 1.4.0; reportar mensajes y bloquear) |
| Unrestricted Web Access | No |
| Age assurance / parental controls | No |

Resultado esperado: **18+**.

---

## App Privacy (etiquetas de privacidad)

- **Tracking:** No (no rastreamos entre apps ni compartimos con data brokers, no hay anuncios).
- **Data collected — todas "Linked to the user", propósito "App Functionality", "Not used for tracking":**

| Categoría | Tipo |
| --- | --- |
| Contact Info | Email Address |
| Contact Info | Name (nombre visible, opcional) |
| User Content | Photos or Videos (fotos de calificaciones, fotos y videos de mensajes y stories) |
| User Content | Emails or Text Messages (mensajes del chat entre usuarios) |
| User Content | Other User Content (calificaciones, notas, bebidas, comentarios, texto de stories) |
| Identifiers | User ID |
| Location | Precise Location (solo al buscar cercanos / dar de alta / sugerirte gente de cerca desde 1.5.0; las coordenadas del lugar que agregas se guardan, la de las sugerencias no). 1.5.0 "Lugares cerca de ti": manda una ubicación aproximada (~1 km) para bajar la lista y no se guarda; no cambia las etiquetas |
| Usage Data | Product Interaction (seguir, calificar, quién vio tus stories) |
| Diagnostics | — no recolectamos crash logs propios (No) |

---

## Cuenta de revisión (no va en el repo)

Configura en DigitalOcean (app `spotmybrew` → api → Environment Variables), como secretos:

- `REVIEW_LOGIN_EMAIL` = un correo que no sea de nadie real, p. ej. `appreview@spotmybrew.com`
- `REVIEW_LOGIN_CODE` = 6 dígitos que elijas

Pon esos mismos dos valores en App Review Information → User name / Password. Con ese correo el API no manda email y acepta solo ese código. Cuando aprueben, puedes cambiar el código.

---

## Antes de "Add for Review" — checklist

- [ ] `api.spotmybrew.com` responde (DNS en Cloudflare). La app de producción apunta ahí; sin DNS, el revisor no puede entrar y la rechazan.
- [ ] Llaves de R2 cargadas (si el revisor sube una foto y falla, es rechazo).
- [ ] `GOOGLE_PLACES_API_KEY` cargada (cercanos al calificar).
- [ ] `REVIEW_LOGIN_EMAIL` / `REVIEW_LOGIN_CODE` cargados y probados.
- [ ] Hay lugares y calificaciones reales en Tijuana (un revisor que ve la app vacía puede rechazar por "funcionalidad mínima", guideline 4.2).
- [ ] El build subido incluye eliminar cuenta, reportar/bloquear y los links legales (build 1.0 (2) o posterior; el (1) que ya subiste no los tiene).
- [ ] `/privacidad`, `/terminos` y `/soporte` publicados.
- [ ] 1.5.0 "Lugares cerca de ti": `GET /v1/nearby/watchlist` desplegado en producción (si no, al prenderlo no vigila nada) y la cuenta de revisión tiene al menos un favorito en Tijuana para que el revisor lo pueda probar.
- [ ] 1.5.0: `https://spotmybrew.com/.well-known/apple-app-site-association` responde JSON (sin redirect) y el App ID `com.spotmybrew.app` tiene la capability **Associated Domains** (la firma automática la agrega; si el archive falla por eso, actívala en developer.apple.com › Identifiers).
