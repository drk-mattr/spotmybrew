import type { Metadata } from "next";
import { notFound } from "next/navigation";
import { getT } from "@/i18n/server";
import { getViewer } from "@/lib/viewer";
import SiteFooter from "@/components/SiteFooter";
import SiteHeader from "@/components/SiteHeader";
import admin from "@/components/admin/Admin.module.css";

export async function generateMetadata(): Promise<Metadata> {
  const t = await getT();
  return { title: t("superadmin.title"), robots: { index: false, follow: false, nocache: true } };
}

// /superadmin solo existe para me.superadmin (SUPERADMIN_EMAILS en el API). Para todos los demás, con o sin sesión: 404.
export default async function SuperadminLayout({ children }: { children: React.ReactNode }) {
  const viewer = await getViewer();
  if (!viewer?.superadmin) notFound();
  const t = await getT();

  return (
    <>
      <SiteHeader />
      <main className={`wrap ${admin.page}`}>
        <div className={admin.head}>
          <h1>{t("superadmin.title")}</h1>
          <p>{viewer.email}</p>
        </div>
        {children}
      </main>
      <SiteFooter />
    </>
  );
}
