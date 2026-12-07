import { cookies } from "next/headers";
import { REF_COOKIE, REF_MAX_AGE, validRef } from "@/lib/invite";

// POST /api/ref { username } → guarda quién te invitó (cookie httpOnly, 30 días). /entrar lo manda en verify.
export async function POST(request: Request) {
  const { username } = await request.json().catch(() => ({}));
  if (!validRef(username)) return new Response(null, { status: 422 });
  (await cookies()).set(REF_COOKIE, username.toLowerCase(), {
    httpOnly: true,
    secure: process.env.NODE_ENV === "production",
    sameSite: "lax",
    path: "/",
    maxAge: REF_MAX_AGE,
  });
  return new Response(null, { status: 204 });
}
