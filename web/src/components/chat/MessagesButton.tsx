"use client";

import Link from "next/link";
import { useEffect, useSyncExternalStore } from "react";
import { useT } from "@/i18n/client";
import { getUnreadMessages, setUnreadMessages, subscribeUnreadMessages } from "@/lib/chat/unread";
import { badgeText } from "../NotificationBell";

export const PaperPlane = ({ size = 22 }: { size?: number }) => (
  <svg width={size} height={size} viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth={2} strokeLinecap="round" strokeLinejoin="round" aria-hidden="true">
    <path d="M21 3 10.5 13.5" />
    <path d="M21 3 14.5 21l-4-7.5L3 9.5z" />
  </svg>
);

// Avión de papel en el header con el número de conversaciones sin leer (bandeja). Lleva a /mensajes.
export default function MessagesButton({ initial }: { initial: number }) {
  const t = useT();
  const stored = useSyncExternalStore(subscribeUnreadMessages, getUnreadMessages, () => null);
  const count = stored?.inbox ?? initial;

  // Lo que pintó el servidor es lo más nuevo al navegar entre páginas.
  useEffect(() => setUnreadMessages({ inbox: initial }), [initial]);

  return (
    <div className="bell">
      <Link href="/mensajes" className="bell-btn" aria-label={t("chat.button", { count })}>
        <PaperPlane />
        {count > 0 && (
          <span className="bell-badge" aria-hidden="true">
            {badgeText(count)}
          </span>
        )}
      </Link>
    </div>
  );
}
