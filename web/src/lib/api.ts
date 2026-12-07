import "server-only";
import { cookies, headers } from "next/headers";
import { isLocale, LOCALE_COOKIE } from "@/i18n/locales";
import { redirect } from "next/navigation";

export const API_URL = process.env.API_URL ?? "http://localhost:3000";
export const TOKEN_COOKIE = "smb_token";

export async function getToken() {
  return (await cookies()).get(TOKEN_COOKIE)?.value;
}

// Idioma para los mensajes del API (errores, correos): el elegido (cookie) o el del navegador.
// Con sesión el API además usa el locale guardado del usuario.
export async function acceptLanguage(): Promise<Record<string, string>> {
  const chosen = (await cookies()).get(LOCALE_COOKIE)?.value;
  const value = isLocale(chosen) ? chosen : (await headers()).get("accept-language");
  return value ? { "Accept-Language": value } : {};
}

export class ApiError extends Error {
  // `code`: código del API cuando lo manda (p. ej. "private_account", contrato v10).
  constructor(public status: number, message: string, public code?: string) {
    super(message);
  }
}

// Llama al API desde Server Components con el token de la cookie.
export async function api<T>(path: string, init: RequestInit = {}): Promise<T> {
  const token = await getToken();
  const res = await fetch(`${API_URL}${path}`, {
    ...init,
    cache: "no-store",
    headers: {
      Accept: "application/json",
      "Content-Type": "application/json",
      ...(await acceptLanguage()),
      ...(token ? { Authorization: `Bearer ${token}` } : {}),
      ...init.headers,
    },
  });

  if (res.status === 401) redirect("/entrar");
  if (!res.ok) {
    const body = await res.json().catch(() => ({}));
    throw new ApiError(res.status, body.error ?? `Error ${res.status}`, typeof body.code === "string" ? body.code : undefined);
  }
  if (res.status === 204) return undefined as T;
  return res.json() as Promise<T>;
}

// Lectura pública desde Server Components: manda el token si hay, pero nunca redirige.
// Regresa null si el API falla (la página se pinta con lo que haya).
export async function publicApi<T>(path: string): Promise<T | null> {
  const token = await getToken();
  try {
    const res = await fetch(`${API_URL}${path}`, {
      cache: "no-store",
      headers: { Accept: "application/json", ...(await acceptLanguage()), ...(token ? { Authorization: `Bearer ${token}` } : {}) },
    });
    return res.ok ? ((await res.json()) as T) : null;
  } catch {
    return null;
  }
}

// Solo rutas internas para regresar después de entrar (evita redirecciones a otros sitios).
export function safeNext(value: string | string[] | undefined) {
  const next = Array.isArray(value) ? value[0] : value;
  return next && next.startsWith("/") && !next.startsWith("//") && !next.startsWith("/\\") ? next : null;
}
