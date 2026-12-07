"use client";

import { useState } from "react";
import { useT } from "@/i18n/client";
import { clientApi } from "@/lib/client";
import { toast } from "./safety/Toaster";

// Aceptar / Rechazar una solicitud para seguirte (contrato v10): POST /v1/me/follow_requests/:id/approve | decline.
// Al terminar se queda el resultado ("Ahora te sigue" / "Solicitud rechazada"). `onDone` avisa a la lista.
export default function RequestActions({ requestId, onDone }: { requestId: number; onDone?: (approved: boolean) => void }) {
  const t = useT();
  const [state, setState] = useState<"idle" | "busy" | "approved" | "declined">("idle");

  async function run(approve: boolean) {
    setState("busy");
    try {
      await clientApi(`/me/follow_requests/${requestId}/${approve ? "approve" : "decline"}`, { method: "POST" });
      setState(approve ? "approved" : "declined");
      onDone?.(approve);
    } catch (e) {
      setState("idle");
      toast(e instanceof Error && e.message ? e.message : t("common.tryAgain"));
    }
  }

  if (state === "approved" || state === "declined")
    return (
      <span className="notif-done" role="status">
        {state === "approved" ? t("notif.acceptedNow") : t("notif.declinedNow")}
      </span>
    );

  return (
    <span className="notif-actions">
      <button type="button" className="notif-follow on" disabled={state === "busy"} onClick={() => run(true)}>
        {t("notif.accept")}
      </button>
      <button type="button" className="notif-follow" disabled={state === "busy"} onClick={() => run(false)}>
        {t("notif.decline")}
      </button>
    </span>
  );
}
