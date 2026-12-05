"use client";

import { useCallback, useEffect, useId, useRef, useState } from "react";
import { useT } from "@/i18n/client";
import { PHOTO_MAX_PX } from "@/lib/client";
import { ADJUSTMENTS, exportPhoto, FILTERS, isEdited, loadPhoto, NO_ADJUSTMENTS, NO_EDIT, renderPhoto, renderThumb, type Adjustments, type PhotoEdit, type PhotoSource } from "@/lib/photoFilters";
import { Camera } from "../Icons";
import s from "./PhotoEditor.module.css";

const PREVIEW_PX = 1200;
const THUMB_PX = 132;

// Estado de una foto editable: el archivo elegido, su versión decodificada y el filtro/ajustes.
// `result()` regresa el archivo a subir (JPEG con el filtro aplicado) o el original si no se tocó.
export function useEditablePhoto() {
  const [file, setFile] = useState<File | null>(null);
  const [source, setSource] = useState<PhotoSource | null>(null);
  const [loading, setLoading] = useState(false);
  const [edit, setEdit] = useState<PhotoEdit>(NO_EDIT);
  const token = useRef(0);

  const set = useCallback(async (next: File | null) => {
    const mine = ++token.current;
    setFile(next);
    setSource(null);
    setEdit(NO_EDIT);
    if (!next) return setLoading(false);
    setLoading(true);
    const decoded = await loadPhoto(next, PHOTO_MAX_PX);
    if (mine !== token.current) return;
    setSource(decoded);
    setLoading(false);
  }, []);

  const result = useCallback(async (): Promise<{ file: File; ready: boolean } | null> => {
    if (!file) return null;
    if (!source || !isEdited(edit)) return { file, ready: false };
    const out = await exportPhoto(source, edit, file.name || "foto.jpg");
    return out ? { file: out, ready: true } : { file, ready: false };
  }, [file, source, edit]);

  return { file, source, loading, edit, setEdit, set, result };
}

type Props = {
  source: PhotoSource | null;
  loading?: boolean;
  edit: PhotoEdit;
  onChange: (edit: PhotoEdit) => void;
  disabled?: boolean;
  // Botones y barra de progreso encima de la vista previa.
  children?: React.ReactNode;
  // Alto máximo de la vista previa (px).
  maxHeight?: number;
};

// Vista previa con filtro + tira de filtros + "Ajustes" (brillo, contraste, calidez, saturación).
export default function PhotoEditor({ source, loading, edit, onChange, disabled, children, maxHeight = 340 }: Props) {
  const t = useT();
  const preview = useRef<HTMLCanvasElement>(null);
  const [adjustOpen, setAdjustOpen] = useState(false);
  const id = useId();

  // Repinta la vista previa en el siguiente cuadro (los sliders mandan muchos cambios seguidos).
  useEffect(() => {
    if (!source || !preview.current) return;
    const frame = requestAnimationFrame(() => preview.current && renderPhoto(preview.current, source, edit, PREVIEW_PX));
    return () => cancelAnimationFrame(frame);
  }, [source, edit]);

  const setAdjust = (key: keyof Adjustments, value: number) => onChange({ ...edit, adjust: { ...edit.adjust, [key]: value } });
  const adjusted = ADJUSTMENTS.some((k) => edit.adjust[k] !== 0);

  return (
    <div className={s.editor}>
      <div className={s.preview} style={{ maxHeight }}>
        {source ? (
          <canvas ref={preview} className={s.canvas} role="img" aria-label={t("photos.yours")} />
        ) : (
          <div className={s.empty}>
            <Camera size={28} />
            <span>{loading ? t("photos.opening") : t("photos.noFilters")}</span>
          </div>
        )}
        {children}
      </div>

      {source && (
        <>
          <div className={s.strip} role="radiogroup" aria-label={t("photos.filters")}>
            {FILTERS.map((f) => (
              <button
                key={f.id}
                type="button"
                role="radio"
                aria-checked={edit.filter === f.id}
                className={s.filter}
                disabled={disabled}
                onClick={() => onChange({ ...edit, filter: f.id })}
              >
                <Thumb source={source} filter={f.id} />
                <span>{f.name}</span>
              </button>
            ))}
          </div>

          <button type="button" className={s.adjustToggle} aria-expanded={adjustOpen} aria-controls={`${id}-adjust`} disabled={disabled} onClick={() => setAdjustOpen(!adjustOpen)}>
            <Sliders />
            {t("photos.adjust")}
            {adjusted && <span className={s.dot} aria-label={t("photos.adjusted")} />}
          </button>
          {adjustOpen && (
            <div id={`${id}-adjust`} className={s.adjust}>
              {ADJUSTMENTS.map((k) => (
                <label key={k} className={s.slider}>
                  <span className={s.sliderHead}>
                    <span>{t(`photos.adjustments.${k}`)}</span>
                    <output>{edit.adjust[k] > 0 ? `+${edit.adjust[k]}` : edit.adjust[k]}</output>
                  </span>
                  <input
                    type="range"
                    min={-100}
                    max={100}
                    step={1}
                    value={edit.adjust[k]}
                    disabled={disabled}
                    onChange={(e) => setAdjust(k, Number(e.target.value))}
                    onDoubleClick={() => setAdjust(k, 0)}
                  />
                </label>
              ))}
              <button type="button" className={s.reset} disabled={disabled || !adjusted} onClick={() => onChange({ ...edit, adjust: NO_ADJUSTMENTS })}>
                {t("photos.reset")}
              </button>
            </div>
          )}
        </>
      )}
    </div>
  );
}

function Thumb({ source, filter }: { source: PhotoSource; filter: string }) {
  const ref = useRef<HTMLCanvasElement>(null);
  useEffect(() => {
    if (ref.current) renderThumb(ref.current, source, { filter, adjust: NO_ADJUSTMENTS }, THUMB_PX);
  }, [source, filter]);
  return <canvas ref={ref} className={s.thumb} aria-hidden="true" />;
}

const Sliders = () => (
  <svg width={18} height={18} viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth={2} strokeLinecap="round" aria-hidden="true">
    <path d="M4 7h10M18 7h2M4 17h4M12 17h8" />
    <circle cx="16" cy="7" r="2" />
    <circle cx="10" cy="17" r="2" />
  </svg>
);
