"use client";

import Link from "next/link";
import { usePathname } from "next/navigation";
import { ADMIN } from "@/lib/copy";
import styles from "./Admin.module.css";

const TABS = [
  { href: "/admin", key: "resumen" },
  { href: "/admin/reportes", key: "reportes" },
  { href: "/admin/reclamos", key: "reclamos" },
  { href: "/admin/usuarios", key: "usuarios" },
  { href: "/admin/lugares", key: "lugares" },
] as const;

export default function AdminTabs({ counts = {} }: { counts?: Partial<Record<(typeof TABS)[number]["key"], number>> }) {
  const path = usePathname();
  return (
    <nav className={styles.tabs} aria-label={ADMIN.title}>
      {TABS.map((t) => (
        <Link key={t.key} href={t.href} aria-current={path === t.href ? "page" : undefined}>
          {ADMIN.tabs[t.key]}
          {counts[t.key] ? <span className={styles.count}>{counts[t.key]}</span> : null}
        </Link>
      ))}
    </nav>
  );
}
