"use client";

import dynamic from "next/dynamic";
import { useEffect, useState } from "react";
import { clientApi } from "@/lib/client";
import { KIND, KINDS, type Kind } from "@/lib/kinds";
import type { Cafe } from "@/lib/types";
import { ADD_RADIUS_M as RADIUS_M } from "@/lib/kinds";

const PlacePicker = dynamic(() => import("./PlacePicker"), { ssr: false, loading: () => <div className="static-map picker-map" /> });

type Pos = { lat: number; lng: number };
type State = { step: "locating" } | { step: "blocked"; reason: string } | { step: "ready"; me: Pos };

// Ubicación fresca (sin caché): para dar de alta hay que estar en el lugar.
function locate(): Promise<Pos> {
  return new Promise((resolve, reject) => {
    if (!navigator.geolocation) return reject(new Error("Tu navegador no comparte ubicación."));
    navigator.geolocation.getCurrentPosition(
      (p) => resolve({ lat: p.coords.latitude, lng: p.coords.longitude }),
      (e) => reject(new Error(e.code === e.PERMISSION_DENIED ? "Bloqueaste el acceso a tu ubicación." : "No pudimos obtener tu ubicación.")),
      { enableHighAccuracy: true, timeout: 15000, maximumAge: 0 },
    );
  });
}

// "¿No está? Agrégala": solo con ubicación. El lugar se guarda donde dejes el pin (máximo 150 m de ti)
// y mandamos tu posición para que el API confirme que estás ahí.
export default function AddPlace({ onCancel, onCreated }: { onCancel: () => void; onCreated: (cafe: Cafe) => void }) {
  const [state, setState] = useState<State>({ step: "locating" });
  const [spot, setSpot] = useState<Pos | null>(null);
  const [name, setName] = useState("");
  const [kind, setKind] = useState<Kind>("coffee");
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);

  function run() {
    locate()
      .then((me) => {
        setState({ step: "ready", me });
        setSpot(me);
      })
      .catch((e) => setState({ step: "blocked", reason: e.message }));
  }

  function request() {
    setState({ step: "locating" });
    run();
  }

  // Se pide la ubicación al abrir (el clic en "¿No está? Agrégala").
  useEffect(run, []);

  async function submit() {
    if (state.step !== "ready" || !spot) return;
    setBusy(true);
    setError(null);
    try {
      const cafe = await clientApi<Cafe>("/cafes", {
        method: "POST",
        body: JSON.stringify({ cafe: { name: name.trim(), lat: spot.lat, lng: spot.lng, kind }, user_lat: state.me.lat, user_lng: state.me.lng }),
      });
      onCreated(cafe);
    } catch (e) {
      setError(e instanceof Error ? e.message : "No se pudo agregar");
      setBusy(false);
    }
  }

  if (state.step === "locating") {
    return (
      <div className="sheet-card add-place" role="status">
        <span className="locating-dot" aria-hidden="true" />
        <b>Buscando tu ubicación…</b>
        <span className="muted" style={{ fontSize: 14 }}>
          Para dar de alta un lugar necesitamos saber que estás ahí. Acepta el permiso de ubicación del navegador.
        </span>
      </div>
    );
  }

  if (state.step === "blocked") {
    return (
      <div className="sheet-card add-place blocked" role="alert">
        <b className="d" style={{ fontSize: 20 }}>
          Necesitamos tu ubicación
        </b>
        <span style={{ fontSize: 14.5, lineHeight: 1.5, color: "var(--note)" }}>
          Para dar de alta un lugar necesitamos tu ubicación — así sabemos que estás ahí. {state.reason}
        </span>
        <ol className="how-to">
          <li>Toca el candado 🔒 junto a la dirección de la página.</li>
          <li>En “Ubicación”, elige “Permitir”.</li>
          <li>Regresa aquí y toca “Intentar de nuevo”.</li>
        </ol>
        <div className="add-actions">
          <button type="button" className="btn dark" onClick={onCancel}>
            Cancelar
          </button>
          <button type="button" className="btn" onClick={request}>
            Intentar de nuevo
          </button>
        </div>
      </div>
    );
  }

  return (
    <form
      className="sheet-card add-place"
      onSubmit={(e) => {
        e.preventDefault();
        submit();
      }}
    >
      <div className="field" role="group" aria-label="¿Qué es?">
        ¿Qué es?
        <div className="chips">
          {KINDS.map((k) => (
            <button key={k} type="button" className="chip" aria-pressed={kind === k} onClick={() => setKind(k)}>
              {KIND[k].label}
            </button>
          ))}
        </div>
      </div>
      <label className="field">
        Nombre del lugar
        <input className="input" style={{ background: "var(--bg)" }} autoFocus value={name} onChange={(e) => setName(e.target.value)} maxLength={120} />
      </label>
      <div className="field">
        ¿Dónde está?
        <div className="picker-wrap">
          <PlacePicker me={state.me} color={KIND[kind].color} onChange={setSpot} />
        </div>
        <span style={{ fontWeight: 400, fontSize: 13 }}>Arrastra el pin a la entrada. Puede quedar hasta a {RADIUS_M} m de ti.</span>
      </div>
      {error && <p className="error">{error}</p>}
      <div className="add-actions">
        <button type="button" className="btn dark" onClick={onCancel}>
          Cancelar
        </button>
        <button className="btn" disabled={name.trim().length < 2 || busy}>
          {busy ? "Agregando…" : "Agregar y calificar"}
        </button>
      </div>
    </form>
  );
}
