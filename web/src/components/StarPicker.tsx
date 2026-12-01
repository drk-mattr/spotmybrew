"use client";

import { useRef } from "react";

// 5 estrellas en cuadros de 60 px: tocar o arrastrar, con medias estrellas.
export default function StarPicker({ value, onChange }: { value: number; onChange: (v: number) => void }) {
  const ref = useRef<HTMLDivElement>(null);

  function fromPointer(clientX: number) {
    const rect = ref.current!.getBoundingClientRect();
    const raw = ((clientX - rect.left) / rect.width) * 5;
    onChange(Math.min(5, Math.max(0.5, Math.ceil(raw * 2) / 2)));
  }

  return (
    <div
      ref={ref}
      className="star-picker"
      role="slider"
      tabIndex={0}
      aria-label="Calificación"
      aria-valuemin={0.5}
      aria-valuemax={5}
      aria-valuenow={value || undefined}
      aria-valuetext={value ? `${value} de 5 estrellas` : "Sin calificar"}
      onPointerDown={(e) => {
        e.currentTarget.setPointerCapture(e.pointerId);
        fromPointer(e.clientX);
      }}
      onPointerMove={(e) => {
        if (e.buttons > 0) fromPointer(e.clientX);
      }}
      onKeyDown={(e) => {
        if (e.key === "ArrowRight" || e.key === "ArrowUp") onChange(Math.min(5, (value || 0) + 0.5));
        if (e.key === "ArrowLeft" || e.key === "ArrowDown") onChange(Math.max(0.5, (value || 1) - 0.5));
      }}
    >
      {[1, 2, 3, 4, 5].map((n) => {
        const fill = Math.max(0, Math.min(1, value - (n - 1)));
        return (
          <span key={n} className={fill > 0 ? "star-box on" : "star-box"} aria-hidden="true">
            ★
            <span className="fill" style={{ width: `${fill * 100}%` }}>
              <span>★</span>
            </span>
          </span>
        );
      })}
    </div>
  );
}
