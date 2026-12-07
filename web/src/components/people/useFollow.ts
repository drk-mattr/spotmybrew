"use client";

import { useState } from "react";
import { clientApi } from "@/lib/client";
import type { FollowStatus } from "@/lib/types";

// Seguir / dejar de seguir / cancelar solicitud (contrato v10). POST a una cuenta privada que no sigues regresa
// `status: "requested"`; DELETE deja de seguir o cancela la solicitud. Optimista: si el API falla, regresa y lanza.
export function useFollow(username: string, initial: FollowStatus, isPrivate = false) {
  const [status, setStatus] = useState<FollowStatus>(initial);
  const [busy, setBusy] = useState(false);

  async function set(follow: boolean): Promise<FollowStatus> {
    const before = status;
    const guess: FollowStatus = follow ? (isPrivate ? "requested" : "following") : "none";
    setStatus(guess);
    setBusy(true);
    try {
      const res = await clientApi<{ status?: FollowStatus; follow_status?: FollowStatus; following?: boolean } | undefined>(
        `/users/${encodeURIComponent(username)}/follow`,
        { method: follow ? "POST" : "DELETE" },
      );
      const next: FollowStatus = follow ? (res?.status ?? res?.follow_status ?? (res?.following === false ? "requested" : "following")) : "none";
      setStatus(next);
      return next;
    } catch (e) {
      setStatus(before);
      throw e;
    } finally {
      setBusy(false);
    }
  }

  return { status, busy, set };
}
