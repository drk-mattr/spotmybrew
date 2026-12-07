"use client";

import Link from "next/link";
import { usePathname, useRouter } from "next/navigation";
import type { ComponentProps, MouseEvent } from "react";

// Volver arriba (contrato v10): clic en "Feed"/logo estando en el feed → scroll arriba y recargar; clic en tu
// perfil estando en tu perfil → scroll arriba. En cualquier otra página es un link normal.
export default function ScrollTopLink({
  scope,
  username,
  onClick,
  ...props
}: ComponentProps<typeof Link> & { scope: "feed" | "profile"; username?: string | null }) {
  const path = usePathname();
  const router = useRouter();

  function here() {
    if (scope === "feed") return path.startsWith("/inicio");
    return Boolean(username) && (path === "/perfil" || decodeURIComponent(path).toLowerCase() === `/u/${username}`.toLowerCase());
  }

  function click(e: MouseEvent<HTMLAnchorElement>) {
    onClick?.(e);
    if (e.defaultPrevented || e.button !== 0 || e.metaKey || e.ctrlKey || e.shiftKey || e.altKey || !here()) return;
    e.preventDefault();
    const smooth = !window.matchMedia("(prefers-reduced-motion: reduce)").matches;
    window.scrollTo({ top: 0, behavior: smooth ? "smooth" : "auto" });
    if (scope === "feed") router.refresh();
  }

  return <Link {...props} onClick={click} />;
}
