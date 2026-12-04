import type { Metadata } from "next";
import Link from "next/link";
import { api } from "@/lib/api";
import { getT } from "@/i18n/server";
import type { NotificationsPage } from "@/lib/types";
import NotificationList from "@/components/NotificationList";

export async function generateMetadata(): Promise<Metadata> {
  return { title: (await getT())("notif.title"), robots: { index: false } };
}

export default async function NotificacionesPage({ searchParams }: { searchParams: Promise<{ before?: string }> }) {
  const { before } = await searchParams;
  const cursor = before && /^\d+$/.test(before) ? before : null;
  const t = await getT();
  const page = await api<NotificationsPage>(`/v1/notifications${cursor ? `?before=${cursor}` : ""}`);

  return (
    <main className="wrap notif-page">
      <div className="page" style={{ gap: 14 }}>
        <h1 className="h1 page-title">{t("notif.title")}</h1>
      </div>
      <div className="list notif-page-body">
        <NotificationList key={cursor ?? "first"} items={page.items} unreadCount={page.unread_count} />
        {page.next_before && (
          <Link className="btn dark" href={`/notificaciones?before=${page.next_before}`}>
            {t("common.more")}
          </Link>
        )}
      </div>
    </main>
  );
}
