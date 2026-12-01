"use client";

import { useState } from "react";
import { useRouter } from "next/navigation";
import { clientApi } from "@/lib/client";
import type { Me } from "@/lib/types";

type Step = "email" | "code" | "username";

export default function EntrarPage() {
  const router = useRouter();
  const [step, setStep] = useState<Step>("email");
  const [email, setEmail] = useState("");
  const [code, setCode] = useState("");
  const [username, setUsername] = useState("");
  const [error, setError] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);

  async function run(fn: () => Promise<void>) {
    setBusy(true);
    setError(null);
    try {
      await fn();
    } catch (e) {
      setError(e instanceof Error ? e.message : "Algo salió mal");
    } finally {
      setBusy(false);
    }
  }

  const sendCode = () =>
    run(async () => {
      await clientApi("/auth/code", { method: "POST", body: JSON.stringify({ email }) });
      setStep("code");
    });

  const verify = (value: string) =>
    run(async () => {
      const res = await fetch("/api/session", { method: "POST", body: JSON.stringify({ email, code: value }) });
      const body = await res.json();
      if (!res.ok) throw new Error(body.error ?? "Código incorrecto");
      if ((body.user as Me).needs_username) setStep("username");
      else router.replace("/inicio");
    });

  const saveUsername = () =>
    run(async () => {
      await clientApi("/me", { method: "PATCH", body: JSON.stringify({ username }) });
      router.replace("/inicio");
    });

  return (
    <main className="page flow" style={{ paddingTop: 80, gap: 28 }}>
      <div style={{ display: "flex", flexDirection: "column", gap: 16 }}>
        {/* eslint-disable-next-line @next/next/no-img-element */}
        <img src="/icon.svg" alt="" width={64} height={64} style={{ borderRadius: 18 }} />
        <span style={{ fontFamily: "var(--display)", fontSize: 22, fontWeight: 700, color: "var(--accent)" }}>SpotMyBrew</span>
        <h1 className="title" style={{ fontSize: 34, lineHeight: 1.1 }}>
          {step === "username" ? "Elige tu @usuario" : "Califica cada café que te tomas"}
        </h1>
        <p className="muted" style={{ margin: 0, fontSize: 16, lineHeight: 1.5 }}>
          {step === "email" && "Entra con tu email. Te mandamos un código, sin contraseñas."}
          {step === "code" && `Te mandamos un código de 6 dígitos a ${email}.`}
          {step === "username" && "Así te van a encontrar tus amigos."}
        </p>
      </div>

      {step === "email" && (
        <form
          onSubmit={(e) => {
            e.preventDefault();
            sendCode();
          }}
          style={{ display: "flex", flexDirection: "column", gap: 20 }}
        >
          <label className="field">
            Tu email
            <input className="input" type="email" autoComplete="email" inputMode="email" required value={email} onChange={(e) => setEmail(e.target.value)} />
          </label>
          {error && <p className="error">{error}</p>}
          <button className="btn" disabled={busy || !email.includes("@")}>
            {busy ? "Enviando…" : "Mandarme el código"}
          </button>
        </form>
      )}

      {step === "code" && (
        <form
          onSubmit={(e) => {
            e.preventDefault();
            verify(code);
          }}
          style={{ display: "flex", flexDirection: "column", gap: 20 }}
        >
          <label className="field">
            Código de 6 dígitos
            <input
              className="input code-input"
              autoComplete="one-time-code"
              inputMode="numeric"
              pattern="[0-9]{6}"
              maxLength={6}
              autoFocus
              value={code}
              onChange={(e) => {
                const value = e.target.value.replace(/\D/g, "").slice(0, 6);
                setCode(value);
                if (value.length === 6) verify(value);
              }}
            />
          </label>
          {error && <p className="error">{error}</p>}
          <button className="btn" disabled={busy || code.length !== 6}>
            {busy ? "Entrando…" : "Entrar"}
          </button>
          <button type="button" className="link-btn" onClick={() => setStep("email")}>
            Cambiar email o reenviar código
          </button>
        </form>
      )}

      {step === "username" && (
        <form
          onSubmit={(e) => {
            e.preventDefault();
            saveUsername();
          }}
          style={{ display: "flex", flexDirection: "column", gap: 20 }}
        >
          <label className="field">
            Usuario
            <input
              className="input"
              autoCapitalize="none"
              autoCorrect="off"
              placeholder="tu_usuario"
              value={username}
              onChange={(e) => setUsername(e.target.value.toLowerCase().replace(/[^a-z0-9_]/g, "").slice(0, 20))}
            />
          </label>
          <span className="muted small">De 3 a 20 letras, números o guion bajo.</span>
          {error && <p className="error">{error}</p>}
          <button className="btn" disabled={busy || username.length < 3}>
            {busy ? "Guardando…" : "Listo"}
          </button>
        </form>
      )}
    </main>
  );
}
