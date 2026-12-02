"use client";

import { useEffect, useRef, useState } from "react";
import { clientApi, uploadPhoto } from "@/lib/client";
import { ratingWord } from "@/lib/format";
import type { Checkin } from "@/lib/types";
import StarPicker from "@/components/StarPicker";
import { Back, Camera, Pencil } from "@/components/Icons";

import { kindOf } from "@/lib/kinds";
import DrinkPicker from "@/components/DrinkPicker";
import { FlowClose, FlowLink, useFlowGo } from "@/components/Flow";

export type RateTarget = { name?: string; cafe_id?: string; place_id?: string; address?: string; kind?: string };

// Paso 2 de 2. `initial` solo lo usa la ruta de desarrollo.
export default function Estrellas({ target, initial, menu = [] }: { target: RateTarget; initial?: { value: number; drink: string | null }; menu?: string[] }) {
  const go = useFlowGo();
  const fileRef = useRef<HTMLInputElement>(null);
  // Las bebidas dependen del tipo de lugar (café o cerveza) y del menú del lugar. El API guarda texto libre.
  const kind = kindOf(target.kind);
  const [value, setValue] = useState(initial?.value ?? 0);
  const [drink, setDrink] = useState<string | null>(initial?.drink ?? null);
  const [noteOpen, setNoteOpen] = useState(false);
  const [note, setNote] = useState("");
  const [photo, setPhoto] = useState<File | null>(null);
  const [preview, setPreview] = useState<string | null>(null);
  const [dragging, setDragging] = useState(false);
  const [progress, setProgress] = useState<number | null>(null);
  const [photoError, setPhotoError] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);

  // Vista previa local; se libera al cambiar de foto o salir de la pantalla.
  const previewRef = useRef<string | null>(null);
  useEffect(() => () => {
    if (previewRef.current) URL.revokeObjectURL(previewRef.current);
  }, []);
  function showPreview(file: File | null) {
    if (previewRef.current) URL.revokeObjectURL(previewRef.current);
    previewRef.current = file ? URL.createObjectURL(file) : null;
    setPreview(previewRef.current);
  }

  function pick(file: File | null | undefined) {
    setPhotoError(null);
    if (!file) return;
    if (!file.type.startsWith("image/") && !/\.(heic|heif)$/i.test(file.name)) return setPhotoError("Eso no parece una foto. Usa JPG, PNG, WEBP o HEIC.");
    if (file.size > 25_000_000) return setPhotoError("La foto pesa demasiado (máximo 25 MB).");
    setPhoto(file);
    showPreview(file);
  }

  function removePhoto() {
    setPhoto(null);
    showPreview(null);
    setPhotoError(null);
    if (fileRef.current) fileRef.current.value = "";
  }

  async function publish(withPhoto = true) {
    setBusy(true);
    setError(null);
    setPhotoError(null);
    try {
      let photoId: string | undefined;
      if (photo && withPhoto) {
        setProgress(0);
        try {
          photoId = await uploadPhoto(photo, setProgress);
        } catch (e) {
          setPhotoError(e instanceof Error ? e.message : "No se pudo subir la foto.");
          setProgress(null);
          setBusy(false);
          return;
        }
        setProgress(null);
      }
      const res = await clientApi<{ checkin: Checkin; cafes_count: number }>("/checkins", {
        method: "POST",
        body: JSON.stringify({
          cafe_id: target.cafe_id,
          place_id: target.cafe_id ? undefined : target.place_id,
          rating: value,
          drink,
          note: note.trim() || undefined,
          photo: photoId,
        }),
      });
      go(`/calificar/listo?cafe=${res.checkin.cafe.id}&n=${res.cafes_count}&r=${value}`, { replace: true });
    } catch (e) {
      setError(e instanceof Error ? e.message : "No se pudo publicar");
      setBusy(false);
    }
  }

  const header = (
    <div className="flow-head">
      <FlowLink href="/calificar" aria-label="Cambiar lugar" className="circle">
        <Back />
      </FlowLink>
      <span className="eyebrow">PASO 2 DE 2</span>
      <FlowClose />
    </div>
  );

  if (!target.cafe_id && !target.place_id) {
    return (
      <main className="flow" style={{ gap: 22 }}>
        {header}
        <p style={{ margin: 0 }}>Elige primero un lugar.</p>
        <FlowLink href="/calificar" className="btn">
          Elegir lugar
        </FlowLink>
      </main>
    );
  }

  return (
    <main
      className="flow"
      style={{ gap: 22 }}
      data-dragging={dragging || undefined}
      onDragOver={(e) => {
        if (!e.dataTransfer.types.includes("Files")) return;
        e.preventDefault();
        setDragging(true);
      }}
      onDragLeave={(e) => e.currentTarget === e.target && setDragging(false)}
      onDrop={(e) => {
        e.preventDefault();
        setDragging(false);
        pick(e.dataTransfer.files?.[0]);
      }}
    >
      {header}

      <div style={{ display: "flex", flexDirection: "column", gap: 4 }}>
        <span style={{ fontSize: 14, color: "var(--muted)" }}>Estás en</span>
        <h1 className="h1" style={{ fontSize: 34, letterSpacing: "-0.03em" }}>
          {target.name}
        </h1>
      </div>

      <section className="rate-card" aria-label="Tu calificación">
        {/* Sin calificar: el número aparece como contorno ("0.0" fantasma) para no saltar al elegir. */}
        <div style={{ display: "flex", alignItems: "baseline", gap: 10 }} aria-live="polite">
          <span className={value ? "rate-num" : "rate-num ghost"} aria-hidden={!value || undefined}>
            {value ? value.toFixed(1) : "0.0"}
          </span>
          <span className="rate-of" aria-hidden={!value || undefined}>
            / 5
          </span>
        </div>
        <span className={value ? "rate-word" : "rate-word prompt"}>{value ? ratingWord(value) : "¿Qué tal estuvo?"}</span>
        <StarPicker value={value} onChange={setValue} />
        <span style={{ fontSize: 12, color: "var(--muted)", marginTop: 4 }}>Toca o arrastra. Se vale media estrella.</span>
      </section>

      <section style={{ display: "flex", flexDirection: "column", gap: 10 }}>
        <span style={{ fontSize: 14, fontWeight: 600 }}>
          ¿Qué tomaste? <span style={{ fontWeight: 400, color: "var(--muted)" }}>opcional</span>
        </span>
        <DrinkPicker kind={kind} menu={menu} value={drink} onChange={setDrink} />
      </section>

      <div style={{ display: "flex", flexDirection: "column", gap: 10 }}>
        {photo && preview ? (
          <div className="photo-preview">
            {/* eslint-disable-next-line @next/next/no-img-element */}
            <img src={preview} alt="Tu foto" />
            {progress != null && (
              <div className="upload-bar" role="progressbar" aria-valuenow={Math.round(progress * 100)} aria-valuemin={0} aria-valuemax={100}>
                <span style={{ width: `${Math.max(4, progress * 100)}%` }} />
              </div>
            )}
            {!busy && (
              <div className="photo-preview-actions">
                <button type="button" onClick={() => fileRef.current?.click()}>
                  Cambiar
                </button>
                <button type="button" onClick={removePhoto}>
                  Quitar
                </button>
              </div>
            )}
          </div>
        ) : (
          <button type="button" className="dropzone" onClick={() => fileRef.current?.click()}>
            <Camera />
            <span>
              <b>Agrega una foto</b>
              <span className="dropzone-hint">Toca para elegir o arrástrala aquí</span>
            </span>
          </button>
        )}
        {photoError && (
          <div className="photo-error" role="alert">
            <span>{photoError}</span>
            {photo && !busy && (
              <span className="photo-error-actions">
                <button type="button" onClick={() => publish(true)}>
                  Reintentar
                </button>
                <button type="button" onClick={() => publish(false)}>
                  Publicar sin foto
                </button>
              </span>
            )}
          </div>
        )}
        <button type="button" className={noteOpen || note ? "extra on" : "extra"} aria-expanded={noteOpen} onClick={() => setNoteOpen(!noteOpen)}>
          <Pencil />
          {note ? "Nota agregada" : "Agregar nota"}
        </button>
        <input ref={fileRef} type="file" accept="image/*,.heic,.heif" hidden onChange={(e) => pick(e.target.files?.[0])} />
        {noteOpen && (
          <textarea className="input" aria-label="Nota" maxLength={500} autoFocus value={note} onChange={(e) => setNote(e.target.value)} placeholder="¿Qué te gustó?" />
        )}
      </div>

      {error && <p className="error">{error}</p>}
      <div className="flow-submit">
        <button className="btn" disabled={!value || busy} onClick={() => publish(true)}>
          {progress != null ? `Subiendo foto… ${Math.round(progress * 100)}%` : busy ? "Publicando…" : "Publicar calificación"}
        </button>
      </div>
    </main>
  );
}
