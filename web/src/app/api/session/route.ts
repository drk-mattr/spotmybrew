import { cookies } from "next/headers";
import { API_URL, TOKEN_COOKIE } from "@/lib/api";

// POST /api/session { email, code } → verifica con el API y guarda el token en una cookie httpOnly.
export async function POST(request: Request) {
  const { email, code } = await request.json();
  const res = await fetch(`${API_URL}/v1/auth/verify`, {
    method: "POST",
    headers: { "Content-Type": "application/json", Accept: "application/json", "User-Agent": "spotmybrew-web" },
    body: JSON.stringify({ email, code }),
  });
  const body = await res.json().catch(() => ({}));
  if (!res.ok) return Response.json({ error: body.error ?? "Código incorrecto" }, { status: res.status });

  (await cookies()).set(TOKEN_COOKIE, body.token, {
    httpOnly: true,
    secure: process.env.NODE_ENV === "production",
    sameSite: "lax",
    path: "/",
    maxAge: 60 * 60 * 24 * 365,
  });
  return Response.json({ user: body.user });
}

// DELETE /api/session → cierra la sesión en el API y borra la cookie.
export async function DELETE() {
  const store = await cookies();
  const token = store.get(TOKEN_COOKIE)?.value;
  if (token) {
    await fetch(`${API_URL}/v1/auth/session`, { method: "DELETE", headers: { Authorization: `Bearer ${token}` } }).catch(() => {});
  }
  store.delete(TOKEN_COOKIE);
  return new Response(null, { status: 204 });
}
