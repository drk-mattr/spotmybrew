# SpotMyBrew Web

Web en Next.js 16 (App Router) de SpotMyBrew, instalable como PWA. Habla con el API de `spotmybrew-api` y se publica en Cloudflare Workers con OpenNext.

## Local

```bash
npm install
API_URL=http://localhost:3000 npm run dev -- -p 3001
```

El API debe tener `WEB_ORIGINS=http://localhost:3001`.

## Cómo funciona la sesión

- `/entrar`: email → código de 6 dígitos → `@usuario` la primera vez.
- `POST /api/session` verifica con el API y guarda el token en la cookie httpOnly `smb_token`.
- Los Server Components llaman al API directo con ese token (`src/lib/api.ts`).
- El navegador llama a `/api/v1/...`, que reenvía al API agregando el token (`src/app/api/v1/[...path]/route.ts`). El token nunca queda expuesto a JavaScript.
- Las fotos suben directo a R2 (`POST /v1/uploads` → `PUT` firmado). **El bucket de R2 necesita CORS** que permita `PUT` desde `https://spotmybrew.com` con los headers `Content-Type`, `Content-MD5` y `Content-Disposition`.

## Pantallas

| Ruta | Pantalla |
| --- | --- |
| `/entrar` | 1 · Entrar |
| `/inicio` | 2 · Feed Amigos / Tijuana |
| `/calificar` | 3 · ¿Dónde estás? (cercanas, búsqueda, agregar a mano) |
| `/calificar/estrellas` | 4 · Estrellas, bebida, nota y foto |
| `/calificar/listo` | 5 · Listo |
| `/cafeterias/[id]` | 6 · Cafetería |
| `/explorar` | 7 · Top Tijuana / Cerca de ti |
| `/u/[username]`, `/perfil` | 8 · Perfil |

## Deploy a Cloudflare

```bash
npx wrangler login
npm run deploy
```

Secreto para las analíticas de links cortos (`/s/<code>`), el mismo valor que `SHORT_LINK_SECRET` del API: `npx wrangler secret put SHORT_LINK_SECRET`.

`wrangler.jsonc` ya trae `API_URL=https://api.spotmybrew.com` y los dominios `spotmybrew.com` y `www.spotmybrew.com` como custom domains (la zona ya está en Cloudflare).
