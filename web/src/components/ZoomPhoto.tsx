"use client";

import { useState } from "react";
import { useT } from "@/i18n/client";
import Lightbox, { type Photo } from "./Lightbox";

// Una foto que se abre en grande al tocarla (tarjetas del feed).
export default function ZoomPhoto({ photo, className }: { photo: Photo; className?: string }) {
  const t = useT();
  const [open, setOpen] = useState(false);
  return (
    <>
      <button type="button" className={`zoom-photo ${className ?? ""}`} onClick={() => setOpen(true)} aria-label={t("photos.viewLarge", { alt: photo.alt })}>
        {/* eslint-disable-next-line @next/next/no-img-element */}
        <img src={photo.src} alt={photo.alt} loading="lazy" />
      </button>
      {open && <Lightbox photos={[photo]} index={0} onIndex={() => {}} onClose={() => setOpen(false)} />}
    </>
  );
}
