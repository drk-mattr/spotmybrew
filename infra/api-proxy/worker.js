// api.spotmybrew.com → API en DigitalOcean App Platform.
// Pasa la petición tal cual (método, headers, cuerpo) y regresa la respuesta sin seguir redirecciones,
// para que las redirecciones de Active Storage a R2 lleguen al cliente.
export default {
  async fetch(request, env) {
    const incoming = new URL(request.url);
    const target = new URL(incoming.pathname + incoming.search, env.ORIGIN);

    const headers = new Headers(request.headers);
    headers.set("X-Forwarded-Host", incoming.host);
    headers.set("X-Forwarded-Proto", "https");
    const ip = request.headers.get("CF-Connecting-IP");
    if (ip) headers.set("X-Forwarded-For", ip);
    // País del visitante (lo da Cloudflare) para las analíticas de links cortos; nunca el que mande el cliente.
    headers.delete("X-Visitor-Country");
    if (request.cf?.country) headers.set("X-Visitor-Country", request.cf.country);

    return fetch(target, {
      method: request.method,
      headers,
      body: ["GET", "HEAD"].includes(request.method) ? undefined : request.body,
      redirect: "manual",
    });
  },
};
