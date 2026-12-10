"use client";

import Link from "next/link";
import { usePathname, useRouter } from "next/navigation";
import { useEffect, useRef, useState, type CSSProperties } from "react";
import { loginHref } from "@/lib/links";
import { useT } from "@/i18n/client";
import { clientApi } from "@/lib/client";
import { useAsk } from "../admin/useAsk";
import SendToSheet, { copyLink } from "../chat/SendToSheet";
import { toast } from "./Toaster";
import ReportDialog, { type ReportDialogHandle } from "./ReportDialog";
import { useDismiss } from "./useDismiss";
import styles from "./Safety.module.css";

export function Dots() {
  return (
    <svg width="20" height="20" viewBox="0 0 24 24" fill="currentColor" aria-hidden="true">
      <circle cx="5" cy="12" r="2" />
      <circle cx="12" cy="12" r="2" />
      <circle cx="19" cy="12" r="2" />
    </svg>
  );
}

// "⋯" de cada check-in: Enviar a… (chat, con sesión) · Copiar enlace · Reportar (no en los propios; sin sesión
// lleva a entrar). `viewerId` undefined = sin sesión. `admin`: agrega "Borrar (admin)" (también en los propios).
// `link`: la URL pública de la calificación (checkinHref), para "Compartir"/"Copiar link".
export default function CheckinMenu({ checkinId, link = null, authorId, viewerId, admin = false }: { checkinId: number; link?: string | null; authorId: number; viewerId?: number | null; admin?: boolean }) {
  const t = useT();
  const router = useRouter();
  const [ask, confirmDialog] = useAsk();
  const ref = useRef<HTMLDetailsElement>(null);
  const report = useRef<ReportDialogHandle>(null);
  const pathname = usePathname();
  // Las tarjetas recortan su contenido (overflow: hidden): el menú va fijo en pantalla, junto al botón.
  const [pos, setPos] = useState<CSSProperties | undefined>();
  const [sending, setSending] = useState(false);
  useDismiss(ref);

  useEffect(() => {
    if (!pos) return;
    const close = () => {
      if (ref.current) ref.current.open = false;
      setPos(undefined);
    };
    window.addEventListener("scroll", close, { passive: true });
    window.addEventListener("resize", close);
    return () => {
      window.removeEventListener("scroll", close);
      window.removeEventListener("resize", close);
    };
  }, [pos]);

  function onToggle() {
    const el = ref.current;
    if (!el?.open) return setPos(undefined);
    const r = el.querySelector("summary")!.getBoundingClientRect();
    const below = window.innerHeight - r.bottom > 120;
    setPos({
      position: "fixed",
      right: Math.max(8, window.innerWidth - r.right),
      ...(below ? { top: r.bottom + 6 } : { bottom: window.innerHeight - r.top + 6, top: "auto" }),
    });
  }

  const own = viewerId != null && viewerId === authorId;
  if (own && !admin && !link) return null;

  function remove() {
    ask({
      title: t("admin.removeTitle"),
      lead: t("admin.removeLead"),
      action: t("admin.deleteCheckin"),
      run: async () => {
        await clientApi(`/admin/checkins/${checkinId}`, { method: "DELETE" });
        toast(t("admin.checkinDeleted"));
        router.refresh();
      },
    });
  }

  return (
    <>
      <details className={styles.menu} ref={ref} onClick={(e) => e.stopPropagation()} onToggle={onToggle}>
        <summary aria-label={t("safety.checkinMenu")}>
          <Dots />
        </summary>
        <div className={styles.pop} style={pos} onClick={() => ref.current && (ref.current.open = false)}>
          {link && viewerId != null && (
            <button type="button" onClick={() => setSending(true)}>
              {t("chat.sendTo")}
            </button>
          )}
          {link && (
            <button type="button" onClick={() => copyLink(link, t)}>
              {t("share.copyLink")}
            </button>
          )}
          {viewerId == null ? (
            <Link href={loginHref(pathname)}>{t("safety.reportCheckin")}</Link>
          ) : (
            !own && (
              <button type="button" onClick={() => report.current?.open()}>
                {t("safety.reportCheckin")}
              </button>
            )
          )}
          {admin && (
            <button type="button" className={styles.danger} onClick={remove}>
              {t("admin.deleteCheckin")}
            </button>
          )}
        </div>
      </details>
      {viewerId != null && !own && <ReportDialog ref={report} target={{ type: "checkin", id: checkinId }} />}
      {admin && confirmDialog}
      {sending && link && viewerId != null && (
        <div style={{ display: "contents" }} onClick={(e) => e.stopPropagation()}>
          <SendToSheet checkinId={checkinId} path={link} meId={viewerId} onClose={() => setSending(false)} />
        </div>
      )}
    </>
  );
}
