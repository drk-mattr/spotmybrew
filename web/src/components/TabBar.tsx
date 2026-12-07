"use client";

import Link from "next/link";
import { usePathname } from "next/navigation";
import { useT } from "@/i18n/client";
import ScrollTopLink from "./ScrollTopLink";

type Tab = "inicio" | "explorar" | "perfil";

function activeTab(path: string): Tab | null {
  if (path.startsWith("/inicio")) return "inicio";
  if (path.startsWith("/explorar") || path.startsWith("/cafeterias")) return "explorar";
  if (path.startsWith("/perfil") || path.startsWith("/u/")) return "perfil";
  return null;
}

// Píldora flotante de 72 px. No se muestra en el flujo de /calificar (vive fuera del layout (app)).
// `username`: el tuyo, para que "Perfil" estando en tu perfil suba hasta arriba (contrato v10).
export default function TabBar({ active, username }: { active?: Tab; username?: string | null }) {
  const path = usePathname();
  const t = useT();
  const tab = active ?? activeTab(path);
  const current = (t: Tab) => (tab === t ? "page" : undefined);

  return (
    <nav className="tabbar" aria-label={t("nav.main")}>
      <ScrollTopLink scope="feed" href="/inicio" aria-current={current("inicio")}>
        <svg width="24" height="24" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" strokeLinejoin="round" aria-hidden="true">
          <path d="M3 10.5 12 3l9 7.5V20a1 1 0 0 1-1 1h-5v-6H9v6H4a1 1 0 0 1-1-1z" />
        </svg>
        {t("nav.home")}
      </ScrollTopLink>
      <Link href="/explorar" aria-current={current("explorar")}>
        <svg width="24" height="24" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" strokeLinejoin="round" aria-hidden="true">
          <circle cx="12" cy="12" r="9" />
          <path d="m15.5 8.5-2 5-5 2 2-5z" />
        </svg>
        {t("nav.explore")}
      </Link>
      <Link href="/calificar" className="rate" aria-label={t("nav.rate")}>
        <svg width="26" height="26" viewBox="0 0 24 24" fill="none" stroke="#120E0B" strokeWidth="2.6" strokeLinecap="round" aria-hidden="true">
          <path d="M12 5v14M5 12h14" />
        </svg>
      </Link>
      <ScrollTopLink scope="profile" username={username} href="/perfil" aria-current={current("perfil")}>
        <svg width="24" height="24" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" strokeLinecap="round" aria-hidden="true">
          <circle cx="12" cy="8" r="4" />
          <path d="M4 21c0-4 4-6 8-6s8 2 8 6" />
        </svg>
        {t("nav.profile")}
      </ScrollTopLink>
    </nav>
  );
}
