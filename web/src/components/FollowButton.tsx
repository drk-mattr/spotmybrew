"use client";

import { useRouter } from "next/navigation";
import { useState } from "react";
import { clientApi } from "@/lib/client";
import { useT } from "@/i18n/client";

export default function FollowButton({ username, initial }: { username: string; initial: boolean }) {
  const router = useRouter();
  const t = useT();
  const [following, setFollowing] = useState(initial);
  const [busy, setBusy] = useState(false);

  async function toggle() {
    setBusy(true);
    try {
      await clientApi(`/users/${encodeURIComponent(username)}/follow`, { method: following ? "DELETE" : "POST" });
      setFollowing(!following);
      router.refresh();
    } finally {
      setBusy(false);
    }
  }

  return (
    <button type="button" className={following ? "pill" : "pill on"} disabled={busy} onClick={toggle}>
      {following ? t("people.followingBtn") : t("people.follow")}
    </button>
  );
}
