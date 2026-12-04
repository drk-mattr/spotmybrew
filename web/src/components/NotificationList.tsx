"use client";

import { useEffect, useState } from "react";
import { useT } from "@/i18n/client";
import type { AppNotification } from "@/lib/types";
import { markRead } from "@/lib/unread";
import { NotificationsEmpty } from "./NotificationBell";
import NotificationRow, { KNOWN_KINDS } from "./NotificationRow";

// Lista de /notificaciones. Al abrirla marca como leídas las de esta página; el punto se queda hasta salir.
export default function NotificationList({ items, unreadCount }: { items: AppNotification[]; unreadCount: number }) {
  const t = useT();
  const shown = items.filter((n) => KNOWN_KINDS.has(n.kind));
  const [fresh, setFresh] = useState(() => new Set(shown.filter((n) => !n.read).map((n) => n.id)));
  const [othersUnread, setOthersUnread] = useState(unreadCount - fresh.size > 0);

  useEffect(() => {
    if (fresh.size > 0) markRead([...fresh]).catch(() => {});
    // Solo al montar: las ids son las que llegaron del servidor.
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);

  async function markAll() {
    await markRead().catch(() => {});
    setFresh(new Set());
    setOthersUnread(false);
  }

  return (
    <>
      {(fresh.size > 0 || othersUnread) && (
        <button type="button" className="link-btn notif-markall" onClick={markAll}>
          {t("notif.markAll")}
        </button>
      )}
      {shown.length === 0 ? (
        <NotificationsEmpty />
      ) : (
        <ul className="notif-list notif-page-list">
          {shown.map((n) => (
            <NotificationRow key={n.id} item={n} fresh={fresh.has(n.id)} />
          ))}
        </ul>
      )}
    </>
  );
}
