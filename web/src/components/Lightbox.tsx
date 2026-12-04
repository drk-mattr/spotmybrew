"use client";

import Link from "next/link";
import { useEffect, useRef } from "react";
import { useT } from "@/i18n/client";
import { Close } from "./Icons";
import LikeButton from "./LikeButton";
import type { Viewer } from "./people/PersonRow";

// `like`: la foto es de un check-in; el visor muestra su corazón.
export type Photo = { src: string; alt: string; caption?: string; href?: string; like?: { checkinId: number; count?: number; liked?: boolean; viewer: Viewer } };

// Visor a pantalla completa: flechas, Escape, deslizar en móvil. Un <dialog> nativo para el foco y el fondo.
export default function Lightbox({ photos, index, onIndex, onClose }: { photos: Photo[]; index: number; onIndex: (i: number) => void; onClose: () => void }) {
  const t = useT();
  const ref = useRef<HTMLDialogElement>(null);
  const touch = useRef<number | null>(null);
  const photo = photos[index];
  const many = photos.length > 1;
  const go = (d: number) => onIndex((index + d + photos.length) % photos.length);

  useEffect(() => {
    const dialog = ref.current;
    if (dialog && !dialog.open) dialog.showModal();
    const onKey = (e: KeyboardEvent) => {
      if (e.key === "ArrowRight" && many) onIndex((index + 1) % photos.length);
      if (e.key === "ArrowLeft" && many) onIndex((index - 1 + photos.length) % photos.length);
    };
    window.addEventListener("keydown", onKey);
    return () => window.removeEventListener("keydown", onKey);
  }, [index, many, photos.length, onIndex]);

  return (
    <dialog
      ref={ref}
      className="lightbox"
      aria-label={photo.alt}
      onClose={onClose}
      onClick={(e) => e.target === e.currentTarget && ref.current?.close()}
      onTouchStart={(e) => (touch.current = e.touches[0].clientX)}
      onTouchEnd={(e) => {
        if (touch.current == null || !many) return;
        const dx = e.changedTouches[0].clientX - touch.current;
        if (Math.abs(dx) > 50) go(dx < 0 ? 1 : -1);
        touch.current = null;
      }}
    >
      {/* eslint-disable-next-line @next/next/no-img-element */}
      <img src={photo.src} alt={photo.alt} className="lightbox-img" />
      <button type="button" className="lightbox-close" onClick={() => ref.current?.close()} aria-label={t("common.close")}>
        <Close size={22} />
      </button>
      {many && (
        <>
          <button type="button" className="lightbox-nav prev" onClick={() => go(-1)} aria-label={t("photos.prev")}>
            ‹
          </button>
          <button type="button" className="lightbox-nav next" onClick={() => go(1)} aria-label={t("photos.next")}>
            ›
          </button>
        </>
      )}
      {(photo.caption || many || photo.like) && (
        <div className="lightbox-bar">
          {photo.caption && (photo.href ? <Link href={photo.href}>{photo.caption}</Link> : <span>{photo.caption}</span>)}
          {photo.like && <LikeButton key={photo.like.checkinId} checkinId={photo.like.checkinId} count={photo.like.count} liked={photo.like.liked} viewer={photo.like.viewer} tone="photo" />}
          {many && (
            <span className="lightbox-count">
              {index + 1} / {photos.length}
            </span>
          )}
        </div>
      )}
    </dialog>
  );
}
