"use client";

import { usePathname, useRouter } from "next/navigation";
import { useRef } from "react";
import { useT } from "@/i18n/client";
import { clientApi } from "@/lib/client";
import { loginHref } from "@/lib/links";
import { getToggle, setToggle, useToggle } from "@/lib/toggles";
import { Repost } from "./Icons";
import { toast } from "./safety/Toaster";
import styles from "./Actions.module.css";

// Repostear un check-in ajeno (contrato v6 §4). Optimista, se corrige con lo que diga el API.
// Sin sesión lleva a entrar. No se muestra en lo tuyo (lo decide quien lo pinta).
export default function RepostButton({ checkinId, count = 0, reposted = false, loggedIn }: { checkinId: number; count?: number; reposted?: boolean; loggedIn: boolean }) {
  const t = useT();
  const router = useRouter();
  const pathname = usePathname();
  const key = `repost:${checkinId}`;
  const state = useToggle(key, { on: reposted, count });
  const n = state.count ?? count;
  const busy = useRef(false);

  async function toggle() {
    if (!loggedIn) return router.push(loginHref(pathname));
    if (busy.current) return;
    busy.current = true;
    const before = getToggle(key) ?? { on: reposted, count };
    const on = !before.on;
    setToggle(key, { on, count: Math.max(0, (before.count ?? 0) + (on ? 1 : -1)) });
    try {
      const res = await clientApi<{ reposted: boolean; reposts_count: number }>(`/checkins/${checkinId}/repost`, { method: on ? "POST" : "DELETE" });
      setToggle(key, { on: Boolean(res?.reposted ?? on), count: res?.reposts_count ?? Math.max(0, (before.count ?? 0) + (on ? 1 : -1)) });
      if (on) toast(t("repost.done"));
    } catch (e) {
      setToggle(key, before);
      toast(e instanceof Error && e.message ? e.message : t("repost.failed"));
    } finally {
      busy.current = false;
    }
  }

  const label = state.on ? t("repost.undo") : t("repost.do");
  return (
    <button type="button" className={styles.action} onClick={toggle} aria-pressed={state.on} aria-label={`${label} (${t("repost.count", { count: n })})`} title={label}>
      <Repost size={19} width={2.1} />
      {n > 0 && <span>{t.n(n)}</span>}
    </button>
  );
}
