"use client";

import { useRouter } from "next/navigation";
import { useRef, useState } from "react";
import { clientApi } from "@/lib/client";
import type { Me } from "@/lib/types";
import DeleteAccount from "./safety/DeleteAccount";
import LegalLinks from "./safety/LegalLinks";

// Píldora "Editar": hoja con cambio de @usuario, "Cerrar sesión", eliminar cuenta y links legales.
export default function EditProfile({ username }: { username: string }) {
  const router = useRouter();
  const dialog = useRef<HTMLDialogElement>(null);
  const [value, setValue] = useState(username);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);

  async function save() {
    setBusy(true);
    setError(null);
    try {
      const me = await clientApi<Me>("/me", { method: "PATCH", body: JSON.stringify({ username: value }) });
      dialog.current?.close();
      router.replace(`/u/${me.username}`);
      router.refresh();
    } catch (e) {
      setError(e instanceof Error ? e.message : "No se pudo guardar");
    } finally {
      setBusy(false);
    }
  }

  async function logout() {
    await fetch("/api/session", { method: "DELETE" });
    router.replace("/entrar");
    router.refresh();
  }

  return (
    <>
      <button type="button" className="pill" onClick={() => dialog.current?.showModal()}>
        Editar
      </button>
      <dialog ref={dialog} className="sheet" aria-labelledby="edit-title" onClick={(e) => e.target === dialog.current && dialog.current?.close()}>
        <form
          method="dialog"
          onSubmit={(e) => {
            e.preventDefault();
            save();
          }}
          style={{ display: "flex", flexDirection: "column", gap: 16 }}
        >
          <h2 id="edit-title" className="h1" style={{ fontSize: 28, letterSpacing: "-0.03em" }}>
            Editar perfil
          </h2>
          <label className="field">
            Tu @usuario
            <input
              className="input"
              autoCapitalize="none"
              autoCorrect="off"
              value={value}
              onChange={(e) => setValue(e.target.value.toLowerCase().replace(/[^a-z0-9_]/g, "").slice(0, 20))}
            />
          </label>
          <span className="muted" style={{ fontSize: 13 }}>
            De 3 a 20 letras, números o guion bajo.
          </span>
          {error && <p className="error">{error}</p>}
          <button className="btn" disabled={busy || value.length < 3 || value === username}>
            {busy ? "Guardando…" : "Guardar"}
          </button>
          <button type="button" className="btn dark" onClick={logout}>
            Cerrar sesión
          </button>
        </form>
        <div style={{ display: "flex", flexDirection: "column", gap: 16, marginTop: 16 }}>
          <DeleteAccount />
          <LegalLinks />
        </div>
      </dialog>
    </>
  );
}
