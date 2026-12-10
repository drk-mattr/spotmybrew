"use client";

import Link from "next/link";
import { useRouter } from "next/navigation";
import { useEffect } from "react";
import type { Cafe } from "@/lib/types";
import { cafeHref } from "@/lib/links";
import { calificaciones, rating } from "@/lib/format";
import { useT } from "@/i18n/client";
import { BRAND } from "@/lib/copy";
import ShareButton from "@/components/ShareButton";
import { FlowClose, useFlow } from "@/components/Flow";

// Pantalla completa naranja con sello rotado "#N LUGARES". En la modal, cerrar regresa a la página de
// atrás y la refresca para que ya salga la calificación nueva (feed, lugar, mapa).
export default function Listo({ cafe, count, mine }: { cafe: Cafe | null; count: number | null; mine: number | null }) {
  const { modal, close } = useFlow();
  const router = useRouter();
  const t = useT();
  useEffect(() => {
    if (!modal) return;
    return () => {
      setTimeout(() => router.refresh(), 0);
    };
  }, [modal, router]);

  return (
    <main className="listo">
      {modal && (
        <div className="listo-close">
          <FlowClose className="circle" />
        </div>
      )}
      {count != null && (
        <div className="stamp" aria-hidden="true">
          <span className="d" style={{ fontSize: 96, lineHeight: 0.9, letterSpacing: "-0.05em" }}>
            #{count}
          </span>
          <span style={{ fontSize: 13, fontWeight: 800, letterSpacing: "0.12em" }}>{t("rate.stampPlaces", { count })}</span>
        </div>
      )}
      <span style={{ fontSize: 13, fontWeight: 800, letterSpacing: "0.1em", position: "relative" }}>{t("rate.published")}</span>
      <h1 className="h1" style={{ fontSize: 88, lineHeight: 0.85, letterSpacing: "-0.05em", position: "relative" }}>
        {t("rate.done")}
      </h1>
      {count != null && (
        <p style={{ margin: 0, fontSize: 20, lineHeight: 1.35, fontWeight: 600, maxWidth: 200, position: "relative" }}>
          {t("rate.placesSoFar", { count })}
        </p>
      )}

      {cafe && (
        <div className="listo-card">
          <div style={{ display: "flex", flexDirection: "column", gap: 4, flex: 1, minWidth: 0 }}>
            <span className="d" style={{ fontSize: 22 }}>
              {cafe.name}
            </span>
            <span style={{ fontSize: 13, color: "var(--muted)" }}>
              {mine != null
                ? t("rate.yoursAvgOf", { rating: rating(mine), ratings: calificaciones(cafe.checkins_count, t) })
                : t("rate.avgOf", { ratings: calificaciones(cafe.checkins_count, t) })}
            </span>
          </div>
          <span className="d" style={{ fontSize: 34, color: "var(--star)" }}>
            {rating(cafe.rating_avg)}
          </span>
        </div>
      )}

      {cafe && (
        <div className="listo-btns">
          <Link className="solid" href={cafeHref(cafe)} replace={modal}>
            {t("home.see")}
          </Link>
          <ShareButton className="outline" title={t("rate.shareTitle", { name: cafe.name, brand: BRAND })} path={cafeHref(cafe)} />
        </div>
      )}
      {modal ? (
        <button type="button" className="listo-link" style={{ marginTop: cafe ? undefined : "auto" }} onClick={close}>
          {t("rate.keepExploring")}
        </button>
      ) : (
        <Link href="/inicio" className="listo-link" style={{ marginTop: cafe ? undefined : "auto" }}>
          {t("rate.backHome")}
        </Link>
      )}
    </main>
  );
}
