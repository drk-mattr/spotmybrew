"use client";

import Link from "next/link";
import { useRouter } from "next/navigation";
import { useRef, useState } from "react";
import { clientApi, uploadPhoto } from "@/lib/client";
import { ratingWord } from "@/lib/format";
import type { Checkin } from "@/lib/types";
import StarPicker from "@/components/StarPicker";
import { Back, Camera, Check, Pencil } from "@/components/Icons";

import { KIND, kindOf } from "@/lib/kinds";

export type RateTarget = { name?: string; cafe_id?: string; place_id?: string; address?: string; kind?: string };

// Paso 2 de 2. `initial` solo lo usa la ruta de desarrollo.
export default function Estrellas({ target, initial }: { target: RateTarget; initial?: { value: number; drink: string | null } }) {
  const router = useRouter();
  const fileRef = useRef<HTMLInputElement>(null);
  // Las bebidas dependen del tipo de lugar (café o cerveza). El API guarda texto libre.
  const drinks = KIND[kindOf(target.kind)].drinks;
  const [value, setValue] = useState(initial?.value ?? 0);
  const [drink, setDrink] = useState<string | null>(initial?.drink ?? null);
  const [noteOpen, setNoteOpen] = useState(false);
  const [note, setNote] = useState("");
  const [photo, setPhoto] = useState<File | null>(null);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);

  async function publish() {
    setBusy(true);
    setError(null);
    try {
      const photoId = photo ? await uploadPhoto(photo) : undefined;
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
      router.replace(`/calificar/listo?cafe=${res.checkin.cafe.id}&n=${res.cafes_count}&r=${value}`);
    } catch (e) {
      setError(e instanceof Error ? e.message : "No se pudo publicar");
      setBusy(false);
    }
  }

  const header = (
    <div className="flow-head">
      <Link href="/calificar" aria-label="Cambiar lugar" className="circle">
        <Back />
      </Link>
      <span className="eyebrow">PASO 2 DE 2</span>
      <span className="spacer" />
    </div>
  );

  if (!target.cafe_id && !target.place_id) {
    return (
      <main className="flow" style={{ gap: 22 }}>
        {header}
        <p style={{ margin: 0 }}>Elige primero un lugar.</p>
        <Link href="/calificar" className="btn">
          Elegir lugar
        </Link>
      </main>
    );
  }

  return (
    <main className="flow" style={{ gap: 22 }}>
      {header}

      <div style={{ display: "flex", flexDirection: "column", gap: 4 }}>
        <span style={{ fontSize: 14, color: "var(--muted)" }}>Estás en</span>
        <h1 className="h1" style={{ fontSize: 34, letterSpacing: "-0.03em" }}>
          {target.name}
        </h1>
      </div>

      <section className="rate-card" aria-label="Tu calificación">
        <div style={{ display: "flex", alignItems: "baseline", gap: 10 }} aria-live="polite">
          <span className={value ? "rate-num" : "rate-num empty-num"}>{value ? value.toFixed(1) : "—"}</span>
          <span className="rate-of">/ 5</span>
        </div>
        <span className="rate-word">{value ? ratingWord(value) : " "}</span>
        <StarPicker value={value} onChange={setValue} />
        <span style={{ fontSize: 12, color: "var(--muted)", marginTop: 4 }}>Toca o arrastra. Se vale media estrella.</span>
      </section>

      <section style={{ display: "flex", flexDirection: "column", gap: 10 }}>
        <span style={{ fontSize: 14, fontWeight: 600 }}>
          ¿Qué tomaste? <span style={{ fontWeight: 400, color: "var(--muted)" }}>opcional</span>
        </span>
        <div className="chips">
          {drinks.map((d) => (
            <button key={d} type="button" className="chip" aria-pressed={drink === d} onClick={() => setDrink(drink === d ? null : d)}>
              {d}
            </button>
          ))}
        </div>
      </section>

      <div style={{ display: "flex", flexDirection: "column", gap: 10 }}>
        <div className="extras">
          <button type="button" className={photo ? "extra on" : "extra"} onClick={() => fileRef.current?.click()} aria-label={photo ? `Foto: ${photo.name}. Cambiar` : "Agregar foto"}>
            {photo ? <Check /> : <Camera />}
            Foto
          </button>
          <button type="button" className={noteOpen || note ? "extra on" : "extra"} aria-expanded={noteOpen} onClick={() => setNoteOpen(!noteOpen)}>
            <Pencil />
            Nota
          </button>
        </div>
        <input ref={fileRef} type="file" accept="image/*" hidden onChange={(e) => setPhoto(e.target.files?.[0] ?? null)} />
        {noteOpen && (
          <textarea className="input" aria-label="Nota" maxLength={500} autoFocus value={note} onChange={(e) => setNote(e.target.value)} placeholder="¿Qué te gustó?" />
        )}
      </div>

      {error && <p className="error">{error}</p>}
      <button className="btn" style={{ marginTop: "auto" }} disabled={!value || busy} onClick={publish}>
        {busy ? "Publicando…" : "Publicar calificación"}
      </button>
    </main>
  );
}
