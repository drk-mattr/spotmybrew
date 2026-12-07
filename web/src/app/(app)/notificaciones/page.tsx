import type { Metadata } from "next";
import Link from "next/link";
import { api, publicApi } from "@/lib/api";
import { getT } from "@/i18n/server";
import type { Me, NotificationsPage } from "@/lib/types";
import { Arrow, Lock } from "@/components/Icons";
import NotificationList from "@/components/NotificationList";

export async function generateMetadata(): Promise<Metadata> {
  return { title: (await getT())("notif.title"), robots: { index: false } };
}

export default async function NotificacionesPage({ searchParams }: { searchParams: Promise<{ before?: string }> }) {
  const { before } = await searchParams;
  const cursor = before && /^\d+$/.test(before) ? before : null;
  const t = await getT();
  const [page, me] = await Promise.all([api<NotificationsPage>(`/v1/notifications${cursor ? `?before=${cursor}` : ""}`), cursor ? null : publicApi<Me>("/v1/me")]);
  // Contrato v10: "Solicitudes (N)" arriba de la lista si hay solicitudes para seguirte pendientes.
  const pending = me?.pending_follow_requests ?? 0;

  return (
    <main className="wrap notif-page">
      <div className="page" style={{ gap: 14 }}>
        <h1 className="h1 page-title">{t("notif.title")}</h1>
      </div>
      <div className="list notif-page-body">
        {pending > 0 && (
          <Link href="/notificaciones/solicitudes" className="notif-requests">
            <span className="notif-requests-icon" aria-hidden="true">
              <Lock size={18} />
            </span>
            <span className="notif-requests-text">
              <b>{t("notif.requests", { count: pending })}</b>
              <span>{t("notif.requestsHint")}</span>
            </span>
            <Arrow size={16} />
          </Link>
        )}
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
