import { API_URL, getToken } from "@/lib/api";

// GET /api/cable → { url } para abrir el WebSocket de Action Cable (chat en tiempo real, contrato v7 §2).
//
// Por qué así: la sesión vive en una cookie httpOnly (el JS de la página no la ve) y el API solo acepta el
// mismo token Bearer en el WebSocket (`/cable?token=`). Los navegadores no dejan poner headers en un
// WebSocket y un Worker de OpenNext no puede hacer de proxy de WebSockets de forma simple, así que esta ruta
// le pasa el token SOLO a la página de nuestro propio origen y SOLO para abrir el socket:
// - responde únicamente a peticiones del mismo sitio (Sec-Fetch-Site / Origin), nunca con CORS;
// - no se guarda en caché (no-store) y el cliente lo usa en memoria, sin localStorage;
// - un script inyectado (XSS) ya podría actuar como el usuario a través de /api/v1, así que el riesgo
//   extra es acotado. Mejora pendiente en el API: un ticket de un solo uso / 60 s para el socket.
const CABLE_URL =
  process.env.CABLE_URL ??
  (/localhost|127\.0\.0\.1/.test(API_URL) ? `${API_URL.replace(/^http/, "ws")}/cable` : "wss://api.spotmybrew.com/cable");

function sameOrigin(request: Request) {
  const site = request.headers.get("sec-fetch-site");
  if (site) return site === "same-origin";
  const origin = request.headers.get("origin") ?? request.headers.get("referer");
  if (!origin) return false;
  try {
    return new URL(origin).host === new URL(request.url).host;
  } catch {
    return false;
  }
}

export async function GET(request: Request) {
  const headers = { "Cache-Control": "no-store, private", "X-Content-Type-Options": "nosniff" };
  if (!sameOrigin(request)) return Response.json({ error: "forbidden" }, { status: 403, headers });
  const token = await getToken();
  if (!token) return Response.json({ error: "unauthorized" }, { status: 401, headers });
  return Response.json({ url: `${CABLE_URL}?token=${encodeURIComponent(token)}` }, { headers });
}
