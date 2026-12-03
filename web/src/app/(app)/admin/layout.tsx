import type { Metadata } from "next";
import { notFound } from "next/navigation";
import { publicApi } from "@/lib/api";
import { ADMIN } from "@/lib/copy";
import type { AdminSummary } from "@/lib/types";
import { getViewer } from "@/lib/viewer";
import AdminTabs from "@/components/admin/AdminTabs";
import styles from "@/components/admin/Admin.module.css";

export const metadata: Metadata = { title: ADMIN.title, robots: { index: false, follow: false } };

// /admin solo existe para admins (me.admin). Sin sesión, el layout de (app) ya manda a /entrar; sin admin, 404.
export default async function AdminLayout({ children }: { children: React.ReactNode }) {
  const viewer = await getViewer();
  if (!viewer?.admin) notFound();
  const summary = await publicApi<AdminSummary>("/v1/admin/summary");

  return (
    <main className={`wrap ${styles.page}`}>
      <div className={styles.head}>
        <h1>{ADMIN.title}</h1>
        <p>{viewer.email}</p>
      </div>
      <AdminTabs counts={{ reportes: summary?.open_reports, reclamos: summary?.pending_claims }} />
      {children}
    </main>
  );
}
