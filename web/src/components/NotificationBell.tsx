"use client";

import Link from "next/link";
import { useEffect, useRef, useState, useSyncExternalStore } from "react";
import { clientApi } from "@/lib/client";
import { useT } from "@/i18n/client";
import type { AppNotification, NotificationsPage } from "@/lib/types";
import { getUnread, markRead, setUnread, subscribeUnread } from "@/lib/unread";
import { Bell } from "./Icons";
import NotificationRow, { KNOWN_KINDS } from "./NotificationRow";

type Panel = { status: "loading" | "error" | "ready"; items: AppNotification[]; fresh: Set<number> };

export const badgeText = (n: number) => (n > 9 ? "9+" : String(n));

// Campana con el número de no leídas. En escritorio abre un panel; en móvil (o sin JS) es un link a /notificaciones.
// `panel={false}`: siempre link (encabezado del mapa en móvil).
export default function NotificationBell({ initial, panel = true }: { initial: number; panel?: boolean }) {
  const t = useT();
  const stored = useSyncExternalStore(subscribeUnread, getUnread, () => null);
  const count = stored ?? initial;
  const [open, setOpen] = useState(false);
  const [data, setData] = useState<Panel>({ status: "loading", items: [], fresh: new Set() });
  const ref = useRef<HTMLDivElement>(null);

  // Lo que pintó el servidor es lo más nuevo al navegar entre páginas.
  useEffect(() => setUnread(initial), [initial]);

  useEffect(() => {
    if (!open) return;
    const onClick = (e: MouseEvent) => {
      if (!ref.current?.contains(e.target as Node)) setOpen(false);
    };
    const onKey = (e: KeyboardEvent) => e.key === "Escape" && setOpen(false);
    document.addEventListener("click", onClick);
    document.addEventListener("keydown", onKey);
    return () => {
      document.removeEventListener("click", onClick);
      document.removeEventListener("keydown", onKey);
    };
  }, [open]);

  async function load() {
    setData((d) => ({ ...d, status: "loading" }));
    try {
      const page = await clientApi<NotificationsPage>("/notifications");
      const items = page.items.filter((n) => KNOWN_KINDS.has(n.kind));
      const fresh = new Set(items.filter((n) => !n.read).map((n) => n.id));
      setData({ status: "ready", items, fresh });
      setUnread(page.unread_count);
      // Abrir el panel marca como leídas las que se ven (el punto se queda mientras siga abierto).
      if (fresh.size > 0) markRead([...fresh]).catch(() => {});
    } catch {
      setData((d) => ({ ...d, status: "error" }));
    }
  }

  function onBell(e: React.MouseEvent) {
    if (!panel || !window.matchMedia("(min-width: 640px)").matches) return;
    e.preventDefault();
    if (open) return setOpen(false);
    setOpen(true);
    load();
  }

  async function markAll() {
    await markRead().catch(() => {});
    setData((d) => ({ ...d, fresh: new Set() }));
  }

  const close = () => setOpen(false);

  return (
    <div className="bell" ref={ref}>
      <Link href="/notificaciones" className="bell-btn" onClick={onBell} aria-label={t("notif.bell", { count })} aria-expanded={panel ? open : undefined} aria-haspopup={panel ? "dialog" : undefined}>
        <Bell size={22} />
        {count > 0 && (
          <span className="bell-badge" aria-hidden="true">
            {badgeText(count)}
          </span>
        )}
      </Link>
      {open && (
        <div className="bell-pop" role="dialog" aria-label={t("notif.title")}>
          <div className="bell-head">
            <b>{t("notif.title")}</b>
            {data.status === "ready" && (data.fresh.size > 0 || count > 0) && (
              <button type="button" className="link-btn" onClick={markAll}>
                {t("notif.markAll")}
              </button>
            )}
          </div>
          <div className="bell-body">
            {data.status === "loading" && data.items.length === 0 ? (
              <p className="bell-note">{t("common.loading")}</p>
            ) : data.status === "error" ? (
              <div className="bell-note">
                <p>{t("common.failed")}</p>
                <button type="button" className="link-btn" onClick={load}>
                  {t("common.retry")}
                </button>
              </div>
            ) : data.items.length === 0 ? (
              <NotificationsEmpty />
            ) : (
              <ul className="notif-list">
                {data.items.map((n) => (
                  <NotificationRow key={n.id} item={n} fresh={data.fresh.has(n.id)} onNavigate={close} />
                ))}
              </ul>
            )}
          </div>
          <Link href="/notificaciones" className="bell-foot" onClick={close}>
            {t("notif.seeAll")}
          </Link>
        </div>
      )}
    </div>
  );
}

export function NotificationsEmpty() {
  const t = useT();
  return (
    <div className="notif-empty">
      <span className="notif-empty-icon" aria-hidden="true">
        <Bell size={26} />
      </span>
      <p>{t("notif.empty")}</p>
    </div>
  );
}
