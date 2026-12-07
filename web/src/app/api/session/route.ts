import { cookies } from "next/headers";
import { acceptLanguage, API_URL, TOKEN_COOKIE } from "@/lib/api";
import { isLocale, LOCALE_COOKIE } from "@/i18n/locales";
import { getT } from "@/i18n/server";
import { REF_COOKIE, validRef } from "@/lib/invite";

// POST /api/session { email, code } → verifica con el API y guarda el token en una cookie httpOnly.
// Contrato v8: si llegó por un link de invitación (cookie smb_ref) manda `ref`; el API solo lo usa si la cuenta es nueva.
export async function POST(request: Request) {
  const { email, code } = await request.json();
  const store = await cookies();
  const ref = store.get(REF_COOKIE)?.value;
  const res = await fetch(`${API_URL}/v1/auth/verify`, {
    method: "POST",
    headers: { "Content-Type": "application/json", Accept: "application/json", "User-Agent": "spotmybrew-web", ...(await acceptLanguage()) },
    body: JSON.stringify({ email, code, ...(validRef(ref) ? { ref } : {}) }),
  });
  const body = await res.json().catch(() => ({}));
  if (!res.ok) return Response.json({ error: body.error ?? (await getT())("auth.wrongCode") }, { status: res.status });
  if (ref) store.delete(REF_COOKIE);

  // Idioma (contrato v6): el que eligió en /entrar (cookie) se guarda en su cuenta; sin cookie, se usa el de su cuenta.
  const chosen = store.get(LOCALE_COOKIE)?.value;
  if (isLocale(chosen)) {
    if (body.user?.locale !== chosen) {
      await fetch(`${API_URL}/v1/me/settings`, {
        method: "PATCH",
        headers: { "Content-Type": "application/json", Accept: "application/json", Authorization: `Bearer ${body.token}` },
        body: JSON.stringify({ locale: chosen }),
      }).catch(() => {});
    }
  } else if (isLocale(body.user?.locale)) {
    store.set(LOCALE_COOKIE, body.user.locale, { path: "/", sameSite: "lax", maxAge: 60 * 60 * 24 * 365 });
  }

  store.set(TOKEN_COOKIE, body.token, {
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
