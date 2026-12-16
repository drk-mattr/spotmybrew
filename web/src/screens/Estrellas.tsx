"use client";

import { useRef, useState } from "react";
import MentionField from "@/components/MentionField";
import { clientApi, uploadPhoto } from "@/lib/client";
import { ratingWord } from "@/lib/format";
import type { Checkin } from "@/lib/types";
import StarPicker from "@/components/StarPicker";
import { Back, Camera, Pencil } from "@/components/Icons";

import { kindOf } from "@/lib/kinds";
import { useT } from "@/i18n/client";
import DrinkPicker from "@/components/DrinkPicker";
import PhotoEditor, { useEditablePhoto } from "@/components/photo/PhotoEditor";
import { FlowClose, FlowLink, useFlowGo } from "@/components/Flow";

export type RateTarget = { name?: string; cafe_id?: string; place_id?: string; address?: string; kind?: string };

// Paso 2 de 2. `initial` solo lo usa la ruta de desarrollo.
export default function Estrellas({ target, initial, menu = [] }: { target: RateTarget; initial?: { value: number; drink: string | null }; menu?: string[] }) {
  const go = useFlowGo();
  const t = useT();
  const fileRef = useRef<HTMLInputElement>(null);
  // Las bebidas dependen del tipo de lugar (café o cerveza) y del menú del lugar. El API guarda texto libre.
  const kind = kindOf(target.kind);
  const [value, setValue] = useState(initial?.value ?? 0);
  const [drink, setDrink] = useState<string | null>(initial?.drink ?? null);
  const [noteOpen, setNoteOpen] = useState(false);
  const [note, setNote] = useState("");
  // La foto con su filtro y ajustes (contrato v7 §1): se sube ya con el filtro aplicado.
  const photoEdit = useEditablePhoto();
  const photo = photoEdit.file;
  // Si ya se exportó con filtro, no se vuelve a exportar al reintentar.
  const exported = useRef<File | null>(null);
  const [dragging, setDragging] = useState(false);
  const [progress, setProgress] = useState<number | null>(null);
  const [photoError, setPhotoError] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);

  function pick(file: File | null | undefined) {
    setPhotoError(null);
    if (!file) return;
    if (!file.type.startsWith("image/") && !/\.(heic|heif)$/i.test(file.name)) return setPhotoError(t("photos.badType"));
    if (file.size > 25_000_000) return setPhotoError(t("photos.tooBig"));
    exported.current = null;
    photoEdit.set(file);
  }

  function removePhoto() {
    exported.current = null;
    photoEdit.set(null);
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
          // Con filtro: JPEG ya listo (no se vuelve a procesar). Sin filtro: el original pasa por preparePhoto.
          const out = exported.current ? { file: exported.current, ready: true } : await photoEdit.result();
          if (out?.ready) exported.current = out.file;
          photoId = await uploadPhoto(out?.file ?? photo, setProgress, out?.ready ? async (f) => f : undefined, t);
        } catch (e) {
          setPhotoError(e instanceof Error ? e.message : t("photos.uploadFailed"));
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
      go(`/calificar/listo?cafe=${encodeURIComponent(res.checkin.cafe.slug ?? String(res.checkin.cafe.id))}&n=${res.cafes_count}&r=${value}`, { replace: true });
    } catch (e) {
      setError(e instanceof Error ? e.message : t("rate.publishFailed"));
      setBusy(false);
    }
  }

  const header = (
    <div className="flow-head">
      <FlowLink href="/calificar" aria-label={t("rate.changePlace")} className="circle">
        <Back />
      </FlowLink>
      <span className="eyebrow">{t("rate.step", { n: 2 })}</span>
      <FlowClose />
    </div>
  );

  if (!target.cafe_id && !target.place_id) {
    return (
      <main className="flow" style={{ gap: 22 }}>
        {header}
        <p style={{ margin: 0 }}>{t("rate.pickFirst")}</p>
        <FlowLink href="/calificar" className="btn">
          {t("rate.pickPlace")}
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
        <span style={{ fontSize: 14, color: "var(--muted)" }}>{t("rate.youreAt")}</span>
        <h1 className="h1" style={{ fontSize: 34, letterSpacing: "-0.03em" }}>
          {target.name}
        </h1>
      </div>

      <section className="rate-card" aria-label={t("rate.yourRating")}>
        {/* Sin calificar: el número aparece como contorno ("0.0" fantasma) para no saltar al elegir. */}
        <div style={{ display: "flex", alignItems: "baseline", gap: 10 }} aria-live="polite">
          <span className={value ? "rate-num" : "rate-num ghost"} aria-hidden={!value || undefined}>
            {value ? value.toFixed(1) : "0.0"}
          </span>
          <span className="rate-of" aria-hidden={!value || undefined}>
            / 5
          </span>
        </div>
        <span className={value ? "rate-word" : "rate-word prompt"}>{value ? ratingWord(value, t) : t("rate.howWasIt")}</span>
        <StarPicker value={value} onChange={setValue} />
        <span style={{ fontSize: 12, color: "var(--muted)", marginTop: 4 }}>{t("rate.starsHint")}</span>
      </section>

      <section style={{ display: "flex", flexDirection: "column", gap: 10 }}>
        <span style={{ fontSize: 14, fontWeight: 600 }}>
          {t("rate.whatDrink")} <span style={{ fontWeight: 400, color: "var(--muted)" }}>{t("rate.optional")}</span>
        </span>
        <DrinkPicker kind={kind} menu={menu} value={drink} onChange={setDrink} />
      </section>

      <div style={{ display: "flex", flexDirection: "column", gap: 10 }}>
        {photo ? (
          <PhotoEditor
            source={photoEdit.source}
            loading={photoEdit.loading}
            edit={photoEdit.edit}
            onChange={(e) => {
              exported.current = null;
              photoEdit.setEdit(e);
            }}
            disabled={busy}
          >
            {progress != null && (
              <div className="upload-bar" role="progressbar" aria-valuenow={Math.round(progress * 100)} aria-valuemin={0} aria-valuemax={100}>
                <span style={{ width: `${Math.max(4, progress * 100)}%` }} />
              </div>
            )}
            {!busy && (
              <div className="photo-preview-actions">
                <button type="button" onClick={() => fileRef.current?.click()}>
                  {t("photos.change")}
                </button>
                <button type="button" onClick={removePhoto}>
                  {t("photos.remove")}
                </button>
              </div>
            )}
          </PhotoEditor>
        ) : (
          <button type="button" className="dropzone" onClick={() => fileRef.current?.click()}>
            <Camera />
            <span>
              <b>{t("photos.add")}</b>
              <span className="dropzone-hint">{t("photos.dropHint")}</span>
            </span>
          </button>
        )}
        {photoError && (
          <div className="photo-error" role="alert">
            <span>{photoError}</span>
            {photo && !busy && (
              <span className="photo-error-actions">
                <button type="button" onClick={() => publish(true)}>
                  {t("common.retry")}
                </button>
                <button type="button" onClick={() => publish(false)}>
                  {t("photos.publishWithout")}
                </button>
              </span>
            )}
          </div>
        )}
        <button type="button" className={noteOpen || note ? "extra on" : "extra"} aria-expanded={noteOpen} onClick={() => setNoteOpen(!noteOpen)}>
          <Pencil />
          {note ? t("rate.noteAdded") : t("rate.addNote")}
        </button>
        <input ref={fileRef} type="file" accept="image/*,.heic,.heif" hidden onChange={(e) => pick(e.target.files?.[0])} />
        {noteOpen && (
          <MentionField className="input" aria-label={t("rate.note")} maxLength={500} autoFocus value={note} onValueChange={setNote} placeholder={t("rate.notePlaceholder")} placement="below" />
        )}
      </div>

      {error && <p className="error">{error}</p>}
      <div className="flow-submit">
        <button className="btn" disabled={!value || busy} onClick={() => publish(true)}>
          {progress != null ? t("photos.uploading", { pct: Math.round(progress * 100) }) : busy ? t("rate.publishing") : t("rate.publish")}
        </button>
      </div>
    </main>
  );
}
