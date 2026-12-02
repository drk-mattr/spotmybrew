import type { Metadata } from "next";
import Link from "next/link";
import { api } from "@/lib/api";
import { NOTIF } from "@/lib/copy";
import type { NotificationsPage } from "@/lib/types";
import NotificationList from "@/components/NotificationList";

export const metadata: Metadata = { title: NOTIF.title, robots: { index: false } };

export default async function NotificacionesPage({ searchParams }: { searchParams: Promise<{ before?: string }> }) {
  const { before } = await searchParams;
  const cursor = before && /^\d+$/.test(before) ? before : null;
  const page = await api<NotificationsPage>(`/v1/notifications${cursor ? `?before=${cursor}` : ""}`);

  return (
    <main className="wrap notif-page">
      <div className="page" style={{ gap: 14 }}>
        <h1 className="h1 page-title">{NOTIF.title}</h1>
      </div>
      <div className="list notif-page-body">
        <NotificationList key={cursor ?? "first"} items={page.items} unreadCount={page.unread_count} />
        {page.next_before && (
          <Link className="btn dark" href={`/notificaciones?before=${page.next_before}`}>
            {NOTIF.more}
          </Link>
        )}
      </div>
    </main>
  );
}
