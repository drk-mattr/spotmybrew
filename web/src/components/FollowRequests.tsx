"use client";

import Link from "next/link";
import { useRouter } from "next/navigation";
import { useState } from "react";
import { useT } from "@/i18n/client";
import { clientApi } from "@/lib/client";
import { timeAgo } from "@/lib/format";
import type { FollowRequest, FollowRequestsPage } from "@/lib/types";
import Avatar from "./Avatar";
import { Back } from "./Icons";
import RequestActions from "./RequestActions";
import { toast } from "./safety/Toaster";

// Solicitudes para seguirte (GET /v1/me/follow_requests, de 30 en 30 con `before`), con Aceptar / Rechazar en cada fila.
export default function FollowRequests({ initial }: { initial: FollowRequestsPage }) {
  const t = useT();
  const router = useRouter();
  const [items, setItems] = useState<FollowRequest[]>(initial.items ?? []);
  const [before, setBefore] = useState<number | null>(initial.next_before ?? null);
  const [loading, setLoading] = useState(false);

  async function more() {
    if (before == null) return;
    setLoading(true);
    try {
      const page = await clientApi<FollowRequestsPage>(`/me/follow_requests?before=${before}`);
      setItems((s) => [...s, ...(page.items ?? []).filter((r) => !s.some((x) => x.id === r.id))]);
      setBefore(page.next_before ?? null);
    } catch (e) {
      toast(e instanceof Error && e.message ? e.message : t("common.failed"));
    } finally {
      setLoading(false);
    }
  }

  return (
    <main className="wrap notif-page">
      <div className="page" style={{ gap: 14 }}>
        <div style={{ display: "flex", alignItems: "center", gap: 10 }}>
          <Link href="/notificaciones" className="head-btn ghost" style={{ width: 40, padding: 0, justifyContent: "center" }} aria-label={t("notif.back")}>
            <Back />
          </Link>
          <h1 className="h1 page-title">{t("notif.requestsTitle")}</h1>
        </div>
        <p style={{ margin: 0, color: "var(--muted)", fontSize: 14 }}>{t("notif.requestsLead")}</p>
      </div>
      <div className="list notif-page-body">
        {items.length === 0 ? (
          <p className="notif-empty" style={{ textAlign: "center", color: "var(--muted)" }}>
            {t("notif.requestsEmpty")}
          </p>
        ) : (
          <ul className="notif-list notif-page-list">
            {items.map((r) => {
              const u = r.user;
              const handle = u.username ? `@${u.username}` : u.display_name || t("common.someone");
              const body = (
                <>
                  <Avatar user={u} size={40} />
                  <span className="notif-text">
                    <span>
                      <b>{handle}</b> {t("notif.followRequest")}
                    </span>
                    <span className="notif-meta">
                      <time dateTime={r.created_at}>{timeAgo(r.created_at, t)}</time>
                    </span>
                  </span>
                </>
              );
              return (
                <li key={r.id} className="notif">
                  {u.username ? (
                    <Link href={`/u/${u.username}`} className="notif-main">
                      {body}
                    </Link>
                  ) : (
                    <div className="notif-main">{body}</div>
                  )}
                  <RequestActions requestId={r.id} onDone={() => router.refresh()} />
                </li>
              );
            })}
          </ul>
        )}
        {before != null && (
          <button type="button" className="btn dark" onClick={more} disabled={loading}>
            {loading ? t("common.loading") : t("common.more")}
          </button>
        )}
      </div>
    </main>
  );
}
