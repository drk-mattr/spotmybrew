"use client";

import { useRouter } from "next/navigation";
import { useRef } from "react";
import { useT } from "@/i18n/client";
import type { FollowStatus } from "@/lib/types";
import Confirm, { type ConfirmHandle } from "./people/Confirm";
import { useFollow } from "./people/useFollow";
import { toast } from "./safety/Toaster";

// Botón del perfil: Seguir · Solicitado (cuenta privada; tocar → cancelar solicitud) · Siguiendo (en una privada,
// dejar de seguir pide confirmación).
export default function FollowButton({ username, initial, isPrivate = false }: { username: string; initial: FollowStatus; isPrivate?: boolean }) {
  const router = useRouter();
  const t = useT();
  const { status, busy, set } = useFollow(username, initial, isPrivate);
  const cancel = useRef<ConfirmHandle>(null);
  const unfollow = useRef<ConfirmHandle>(null);

  async function run(follow: boolean) {
    try {
      const next = await set(follow);
      if (next === "requested") toast(t("people.requestSent", { user: username }));
      router.refresh();
    } catch (e) {
      toast(e instanceof Error && e.message ? e.message : t("common.tryAgain"));
    }
  }

  function click() {
    if (status === "none") return run(true);
    if (status === "requested") return cancel.current?.open();
    // Cuenta privada: dejar de seguir te quita el acceso a sus posts; se confirma.
    if (isPrivate) return unfollow.current?.open();
    return run(false);
  }

  return (
    <>
      <button type="button" className={status === "none" ? "pill on" : "pill"} disabled={busy} onClick={click} aria-pressed={status !== "none"}>
        {status === "following" ? t("people.followingBtn") : status === "requested" ? t("people.requested") : t("people.follow")}
      </button>
      <Confirm
        ref={cancel}
        title={t("people.cancelRequestTitle", { user: username })}
        action={t("people.cancelRequest")}
        onConfirm={async () => {
          await set(false);
          router.refresh();
        }}
      />
      {isPrivate && (
        <Confirm
          ref={unfollow}
          title={t("people.unfollowTitle", { user: username })}
          action={t("people.unfollow")}
          onConfirm={async () => {
            await set(false);
            router.refresh();
          }}
        />
      )}
    </>
  );
}
