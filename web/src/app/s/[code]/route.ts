import { API_URL } from "@/lib/api";

// Link corto https://spotmybrew.com/s/<code> → la URL pública de siempre (/cafeterias/<slug>, ?checkin=…, /u/…, /i/…).
// El API cuenta el clic (únicos, plataforma, país, dominio de origen; nada de IPs guardadas) y regresa a dónde ir.
// Con la app instalada en el teléfono, iOS/Android abren /s/ directo en la app (universal link / app link) y la app
// le pide el destino al API; aquí solo llegan los que no tienen la app, la compu y las vistas previas.
// SHORT_LINK_SECRET (el mismo valor en el API y aquí, como secreto de Wrangler) deja que el API confíe en los datos
// del visitante que le mandamos; sin él, el API cuenta el clic con lo que ve (el servidor de la web).
const CODE = /^[1-9A-HJ-NP-Za-km-z]{4,12}$/;

export const dynamic = "force-dynamic";

export async function GET(request: Request, { params }: { params: Promise<{ code: string }> }) {
  const { code } = await params;
  const home = new URL("/", request.url);
  if (!CODE.test(code)) return redirect(home);

  const h = request.headers;
  const secret = process.env.SHORT_LINK_SECRET;
  try {
    const res = await fetch(`${API_URL}/v1/links/${code}/open`, {
      method: "POST",
      cache: "no-store",
      headers: { Accept: "application/json", "Content-Type": "application/json", ...(secret ? { "X-Short-Link-Secret": secret } : {}) },
      body: JSON.stringify({
        via: "web",
        visitor_ip: h.get("cf-connecting-ip") ?? h.get("x-forwarded-for")?.split(",")[0]?.trim() ?? undefined,
        visitor_ua: h.get("user-agent") ?? "",
        visitor_country: h.get("cf-ipcountry") ?? undefined,
        referrer: h.get("referer") ?? undefined,
      }),
      signal: AbortSignal.timeout(4000),
    });
    if (!res.ok) return redirect(home);
    const { path } = (await res.json()) as { path?: string };
    // Solo rutas de este sitio (el API ya lo valida; por si acaso).
    if (typeof path !== "string" || !path.startsWith("/") || path.startsWith("//")) return redirect(home);
    return redirect(new URL(path, request.url));
  } catch {
    return redirect(home);
  }
}

// 302 sin caché: cada clic tiene que llegar aquí para contarse.
function redirect(url: URL) {
  return new Response(null, { status: 302, headers: { Location: url.toString(), "Cache-Control": "no-store", "X-Robots-Tag": "noindex" } });
}
