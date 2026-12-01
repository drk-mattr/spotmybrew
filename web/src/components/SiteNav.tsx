"use client";

import Link from "next/link";
import { usePathname } from "next/navigation";
import { loginHref } from "@/lib/links";

const LINKS = [
  { href: "/", label: "Mapa", match: (p: string) => p === "/" },
  { href: "/explorar", label: "Explorar", match: (p: string) => p.startsWith("/explorar") || p.startsWith("/cafeterias") },
  { href: "/inicio", label: "Feed", match: (p: string) => p.startsWith("/inicio") },
];

export default function SiteNav({ loggedIn }: { loggedIn: boolean }) {
  const path = usePathname();
  return (
    <nav className="site-nav" aria-label="Secciones">
      {LINKS.map((l) => (
        // El feed pide sesión: sin ella, pasa por /entrar y regresa.
        <Link key={l.href} href={loggedIn || l.href !== "/inicio" ? l.href : loginHref(l.href)} aria-current={l.match(path) ? "page" : undefined}>
          {l.label}
        </Link>
      ))}
    </nav>
  );
}
