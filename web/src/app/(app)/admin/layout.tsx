import type { Metadata } from "next";
import { notFound } from "next/navigation";
import { publicApi } from "@/lib/api";
import { getT } from "@/i18n/server";
import type { AdminSummary } from "@/lib/types";
import { getViewer } from "@/lib/viewer";
import AdminTabs from "@/components/admin/AdminTabs";
import styles from "@/components/admin/Admin.module.css";

export async function generateMetadata(): Promise<Metadata> {
  return { title: (await getT())("admin.title"), robots: { index: false, follow: false } };
}

// /admin solo existe para admins (me.admin). Sin sesión, el layout de (app) ya manda a /entrar; sin admin, 404.
export default async function AdminLayout({ children }: { children: React.ReactNode }) {
  const viewer = await getViewer();
  const t = await getT();
  if (!viewer?.admin) notFound();
  const summary = await publicApi<AdminSummary>("/v1/admin/summary");

  return (
    <main className={`wrap ${styles.page}`}>
      <div className={styles.head}>
        <h1>{t("admin.title")}</h1>
        <p>{viewer.email}</p>
      </div>
      <AdminTabs counts={{ reportes: summary?.open_reports, reclamos: summary?.pending_claims }} />
      {children}
    </main>
  );
}
