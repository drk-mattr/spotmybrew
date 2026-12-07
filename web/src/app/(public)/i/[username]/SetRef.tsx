"use client";

import { useEffect } from "react";

// Al abrir un link de invitación sin sesión: guarda la cookie smb_ref (httpOnly, la pone el servidor).
export default function SetRef({ username }: { username: string }) {
  useEffect(() => {
    fetch("/api/ref", { method: "POST", headers: { "Content-Type": "application/json" }, body: JSON.stringify({ username }) }).catch(() => {});
  }, [username]);
  return null;
}
