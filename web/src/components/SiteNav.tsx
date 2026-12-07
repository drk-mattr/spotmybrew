"use client";

import Link from "next/link";
import ScrollTopLink from "./ScrollTopLink";
import { usePathname } from "next/navigation";
import { loginHref } from "@/lib/links";
import { useT } from "@/i18n/client";
import type { MessageKey } from "@/i18n/translate";

const LINKS: { href: string; label: MessageKey; match: (p: string) => boolean }[] = [
  { href: "/", label: "nav.map", match: (p: string) => p === "/" },
  { href: "/explorar", label: "nav.explore", match: (p: string) => p.startsWith("/explorar") || p.startsWith("/cafeterias") },
  { href: "/inicio", label: "nav.feed", match: (p: string) => p.startsWith("/inicio") },
];

export default function SiteNav({ loggedIn }: { loggedIn: boolean }) {
  const path = usePathname();
  const t = useT();
  return (
    <nav className="site-nav" aria-label={t("nav.sections")}>
      {LINKS.map((l) =>
        // El feed pide sesión: sin ella, pasa por /entrar y regresa. Estando en el feed: arriba y recargar.
        l.href === "/inicio" && loggedIn ? (
          <ScrollTopLink key={l.href} scope="feed" href={l.href} aria-current={l.match(path) ? "page" : undefined}>
            {t(l.label)}
          </ScrollTopLink>
        ) : (
          <Link key={l.href} href={loggedIn || l.href !== "/inicio" ? l.href : loginHref(l.href)} aria-current={l.match(path) ? "page" : undefined}>
            {t(l.label)}
          </Link>
        ),
      )}
    </nav>
  );
}
