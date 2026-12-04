"use client";

import { useState } from "react";
import { useT } from "@/i18n/client";
import Lightbox, { type Photo } from "./Lightbox";

// Cuadrícula de fotos (ficha del lugar, perfil) que abre el visor.
export default function PhotoGrid({ photos, title, max }: { photos: Photo[]; title: string; max?: number }) {
  const t = useT();
  const [open, setOpen] = useState<number | null>(null);
  if (photos.length === 0) return null;
  const shown = max ? photos.slice(0, max) : photos;
  const extra = photos.length - shown.length;

  return (
    <section className="photo-section" aria-label={title}>
      <span className="eyebrow">
        {title} <span className="photo-count">{photos.length}</span>
      </span>
      <div className="photo-grid" data-count={Math.min(shown.length, 5)}>
        {shown.map((p, i) => (
          <button key={p.src + i} type="button" className="photo-tile" onClick={() => setOpen(i)} aria-label={t("photos.view", { alt: p.alt })}>
            {/* eslint-disable-next-line @next/next/no-img-element */}
            <img src={p.src} alt="" loading="lazy" />
            {i === shown.length - 1 && extra > 0 && <span className="photo-more">+{extra}</span>}
          </button>
        ))}
      </div>
      {open != null && <Lightbox photos={photos} index={open} onIndex={setOpen} onClose={() => setOpen(null)} />}
    </section>
  );
}
