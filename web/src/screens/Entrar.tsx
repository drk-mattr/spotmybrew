"use client";

import { useEffect, useRef, useState } from "react";
import { useRouter } from "next/navigation";
import { clientApi } from "@/lib/client";
import type { Me } from "@/lib/types";
import Link from "next/link";
import { Arrow, LatteArt } from "@/components/Icons";
import KindIcon from "@/components/KindIcon";
import BrandLogo from "@/components/BrandLogo";
import LanguagePicker from "@/components/LanguagePicker";
import { useT } from "@/i18n/client";

type Step = "email" | "code" | "username";
const EMPTY = ["", "", "", "", "", ""];

// Email → código de 6 dígitos → @usuario la primera vez. `initial`: la ruta de desarrollo, y /entrar
// con sesión sin @usuario (empieza en el paso "username").
// `next`: ruta interna a la que regresar al terminar (ya validada en el servidor).
// `invitedBy`: @usuario del link de invitación (cookie smb_ref) para mostrar "Te invitó @x".
export default function Entrar({ initial, next = "/inicio", invitedBy }: { initial?: { step: Step; email?: string; code?: string; username?: string }; next?: string; invitedBy?: string }) {
  const router = useRouter();
  const t = useT();
  const [step, setStep] = useState<Step>(initial?.step ?? "email");
  const [email, setEmail] = useState(initial?.email ?? "");
  const [digits, setDigits] = useState<string[]>(() => EMPTY.map((_, i) => initial?.code?.[i] ?? ""));
  // Sugerencia: el @usuario automático que el API le puso al crear la cuenta.
  const [username, setUsername] = useState(initial?.username ?? "");
  const [error, setError] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);
  const boxes = useRef<(HTMLInputElement | null)[]>([]);
  const code = digits.join("");

  async function run(fn: () => Promise<void>) {
    setBusy(true);
    setError(null);
    try {
      await fn();
    } catch (e) {
      setError(e instanceof Error ? e.message : t("auth.failed"));
    } finally {
      setBusy(false);
    }
  }

  const sendCode = () =>
    run(async () => {
      await clientApi("/auth/code", { method: "POST", body: JSON.stringify({ email }) });
      setDigits(EMPTY);
      setStep("code");
      requestAnimationFrame(() => boxes.current[0]?.focus());
    });

  // Al flujo de calificar se llega con carga completa: una navegación suave a /calificar se abre como
  // modal (ruta interceptada) y quedaría encima de esta pantalla.
  const goNext = () => (next.startsWith("/calificar") ? window.location.replace(next) : router.replace(next));

  const verify = (value: string, forEmail: string = email) =>
    run(async () => {
      const res = await fetch("/api/session", { method: "POST", body: JSON.stringify({ email: forEmail, code: value }) });
      const body = await res.json();
      if (!res.ok) throw new Error(body.error ?? t("auth.wrongCode"));
      const me = body.user as Me;
      if (me.needs_username) {
        setUsername(me.username ?? "");
        setStep("username");
      }
      else goNext();
    });

  // Link del correo: /entrar#e=<email>&c=<código>. El fragmento nunca llega al servidor;
  // lo leemos aquí, lo borramos de la barra y entramos solos.
  useEffect(() => {
    const params = new URLSearchParams(window.location.hash.slice(1));
    const linkEmail = params.get("e");
    const linkCode = params.get("c");
    if (!linkEmail || !linkCode || !/^\d{6}$/.test(linkCode)) return;
    // Fuera del render del efecto; el cleanup evita doble envío en StrictMode.
    const timer = setTimeout(() => {
      window.history.replaceState(null, "", window.location.pathname + window.location.search);
      setEmail(linkEmail);
      setDigits(linkCode.split(""));
      setStep("code");
      verify(linkCode, linkEmail);
    }, 0);
    return () => clearTimeout(timer);
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);

  const saveUsername = () =>
    run(async () => {
      await clientApi("/me", { method: "PATCH", body: JSON.stringify({ username }) });
      goNext();
    });

  function typeDigits(index: number, raw: string) {
    const typed = raw.replace(/\D/g, "");
    const next = [...digits];
    if (!typed) next[index] = "";
    // Si pegan o el teclado autocompleta el código, se reparte en las casillas.
    for (let i = 0; i < typed.length && index + i < 6; i++) next[index + i] = typed[i];
    setDigits(next);
    const focus = Math.min(5, index + Math.max(typed.length, 0));
    if (typed) boxes.current[focus]?.focus();
    const value = next.join("");
    if (value.length === 6 && !busy) verify(value);
  }

  function submit() {
    if (step === "email") sendCode();
    else if (step === "code") verify(code);
    else saveUsername();
  }

  const canSubmit =
    !busy && (step === "email" ? /.+@.+\..+/.test(email) : step === "code" ? code.length === 6 : username.length >= 3);

  return (
    <div className="entrar">
    {/* Escritorio: mitad izquierda con la marca y la portada; la forma va a la derecha. */}
    <aside className="entrar-art" aria-hidden="true">
      <div className="entrar-art-latte">
        <LatteArt size={440} />
      </div>
      <div className="entrar-art-copy">
        <BrandLogo variant="wordmark" size={92} decorative />
        <span className="entrar-art-tag">THE BREW SOCIAL NETWORK</span>
        <span className="entrar-art-title">{t("auth.artTitle")}</span>
        <span className="entrar-art-cards">
          <span className="entrar-chip" style={{ ["--k" as string]: "var(--coffee)" }}>
            <KindIcon kind="coffee" size={16} /> {t("kinds.coffee.label")} <b>★ 4.8</b>
          </span>
          <span className="entrar-chip" style={{ ["--k" as string]: "var(--beer)" }}>
            <KindIcon kind="beer" size={16} /> {t("kinds.beer.label")} <b>★ 4.6</b>
          </span>
        </span>
      </div>
    </aside>
    <main className="entrar-main" style={{ minHeight: "100dvh", position: "relative", overflow: "hidden", display: "flex", flexDirection: "column" }}>
      <div className="entrar-latte" style={{ position: "absolute", top: -190, right: -150, width: 440, height: 440 }}>
        <LatteArt />
      </div>
      <Link
        href="/"
        aria-label={t("auth.brandLink")}
        style={{ padding: "max(64px, calc(env(safe-area-inset-top) + 20px)) 28px 0", display: "flex", alignItems: "center", gap: 10, position: "relative", alignSelf: "flex-start", textDecoration: "none", color: "var(--ink)" }}
      >
        <BrandLogo size={44} decorative eager />
        <span className="d" style={{ fontSize: 20, letterSpacing: "-0.02em" }}>
          SpotMyBrew
        </span>
      </Link>

      <div style={{ marginTop: "auto", padding: "48px 28px calc(40px + env(safe-area-inset-bottom))", display: "flex", flexDirection: "column", gap: 24, position: "relative" }}>
        <div style={{ display: "flex", flexDirection: "column", gap: 14 }}>
          <h1 className="h1" style={{ fontSize: 52, lineHeight: 0.95 }}>
            {t("auth.title")}
          </h1>
          <p style={{ margin: 0, fontSize: 16, lineHeight: 1.5, color: "var(--muted)" }}>{t("auth.lead")}</p>
          {invitedBy && step !== "username" && (
            <p className="entrar-invited" role="status">
              {t("invite.invitedBy", { user: invitedBy })}
            </p>
          )}
        </div>

        {step === "email" && (
          <div style={{ display: "flex", flexDirection: "column", gap: 8, alignItems: "flex-start" }}>
            <span style={{ fontSize: 13, fontWeight: 600, color: "var(--muted)" }}>{t("auth.chooseLanguage")}</span>
            <LanguagePicker />
          </div>
        )}

        <form
          id="entrar"
          onSubmit={(e) => {
            e.preventDefault();
            if (canSubmit) submit();
          }}
          style={{ display: "flex", flexDirection: "column", gap: 12 }}
        >
          {step === "username" ? (
            <label className="field">
              {t("auth.pickUsername")}
              <input
                className="input"
                autoCapitalize="none"
                autoCorrect="off"
                autoFocus
                placeholder={t("auth.usernamePlaceholder")}
                value={username}
                onChange={(e) => setUsername(e.target.value.toLowerCase().replace(/[^a-z0-9_]/g, "").slice(0, 20))}
              />
            </label>
          ) : (
            <label className="field">
              {t("auth.email")}
              <input
                className="input"
                type="email"
                autoComplete="email"
                inputMode="email"
                required
                value={email}
                onChange={(e) => {
                  setEmail(e.target.value);
                  if (step === "code") setStep("email");
                }}
              />
            </label>
          )}

          {step === "code" && (
            <div role="group" aria-label={t("auth.codeLabel")} style={{ display: "grid", gridTemplateColumns: "repeat(6, minmax(0, 1fr))", gap: 8 }}>
              {digits.map((d, i) => (
                <input
                  key={i}
                  ref={(el) => {
                    boxes.current[i] = el;
                  }}
                  aria-label={t("auth.digit", { n: i + 1 })}
                  inputMode="numeric"
                  autoComplete={i === 0 ? "one-time-code" : "off"}
                  value={d}
                  onChange={(e) => typeDigits(i, e.target.value)}
                  onFocus={(e) => e.target.select()}
                  onKeyDown={(e) => {
                    if (e.key === "Backspace" && !d && i > 0) {
                      e.preventDefault();
                      const next = [...digits];
                      next[i - 1] = "";
                      setDigits(next);
                      boxes.current[i - 1]?.focus();
                    }
                  }}
                  className={d ? "digit filled" : "digit"}
                />
              ))}
            </div>
          )}
          {error && <p className="error">{error}</p>}
        </form>

        <button type="submit" form="entrar" className="btn" disabled={!canSubmit}>
          {busy ? (step === "email" ? t("auth.sending") : t("auth.entering")) : t("auth.submit")}
          {!busy && <Arrow />}
        </button>
        <p style={{ margin: 0, fontSize: 13, textAlign: "center", color: "var(--muted)" }}>
          {step === "username" ? t("auth.usernameHint") : t("auth.noPasswords")}
        </p>
      </div>
    </main>
    </div>
  );
}
