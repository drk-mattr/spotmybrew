import { acceptLanguage, API_URL, getToken } from "@/lib/api";

// Proxy para el navegador: agrega el token de la cookie httpOnly y reenvía a API_URL/v1/...
async function forward(request: Request, { params }: { params: Promise<{ path: string[] }> }) {
  const { path } = await params;
  const url = new URL(request.url);
  const token = await getToken();

  const headers: Record<string, string> = { Accept: "application/json", ...(await acceptLanguage()) };
  const contentType = request.headers.get("content-type");
  if (contentType) headers["Content-Type"] = contentType;
  if (token) headers.Authorization = `Bearer ${token}`;
  const forwardedFor = request.headers.get("x-forwarded-for");
  if (forwardedFor) headers["X-Forwarded-For"] = forwardedFor;

  const hasBody = !["GET", "HEAD"].includes(request.method);
  const res = await fetch(`${API_URL}/v1/${path.map(encodeURIComponent).join("/")}${url.search}`, {
    method: request.method,
    headers,
    body: hasBody ? await request.text() : undefined,
    cache: "no-store",
  });

  return new Response(res.status === 204 ? null : await res.text(), {
    status: res.status,
    headers: { "Content-Type": res.headers.get("content-type") ?? "application/json" },
  });
}

export { forward as GET, forward as POST, forward as PATCH, forward as DELETE };
