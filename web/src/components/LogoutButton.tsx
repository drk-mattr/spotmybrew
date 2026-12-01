"use client";

import { useRouter } from "next/navigation";

export default function LogoutButton() {
  const router = useRouter();
  return (
    <button
      type="button"
      className="btn small secondary"
      onClick={async () => {
        await fetch("/api/session", { method: "DELETE" });
        router.replace("/entrar");
        router.refresh();
      }}
    >
      Salir
    </button>
  );
}
