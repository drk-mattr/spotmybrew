"use client";

import Link from "next/link";
import { usePathname } from "next/navigation";
import { useT } from "@/i18n/client";
import styles from "./Admin.module.css";

const TABS = [
  { href: "/admin", key: "resumen" },
  { href: "/admin/reportes", key: "reportes" },
  { href: "/admin/reclamos", key: "reclamos" },
  { href: "/admin/usuarios", key: "usuarios" },
  { href: "/admin/lugares", key: "lugares" },
] as const;

export default function AdminTabs({ counts = {} }: { counts?: Partial<Record<(typeof TABS)[number]["key"], number>> }) {
  const t = useT();
  const path = usePathname();
  return (
    <nav className={styles.tabs} aria-label={t("admin.title")}>
      {TABS.map((tab) => (
        <Link key={tab.key} href={tab.href} aria-current={path === tab.href ? "page" : undefined}>
          {t(`admin.tabs.${tab.key}`)}
          {counts[tab.key] ? <span className={styles.count}>{t.n(counts[tab.key] ?? 0)}</span> : null}
        </Link>
      ))}
    </nav>
  );
}
