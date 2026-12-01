"use client";

import Link from "next/link";
import { useRouter } from "next/navigation";
import { use, useState } from "react";
import { clientApi, uploadPhoto } from "@/lib/client";
import StarPicker from "@/components/StarPicker";
import type { Checkin } from "@/lib/types";

const DRINKS = ["Americano", "Latte", "Cappuccino", "Cold brew", "Otro"];
const WORDS = ["", "Nel", "Meh", "Está bien", "Muy bueno", "¡Brutal!"];

type Params = { name?: string; cafe_id?: string; place_id?: string; address?: string };

export default function EstrellasPage({ searchParams }: { searchParams: Promise<Params> }) {
  const params = use(searchParams);
  const router = useRouter();
  const [value, setValue] = useState(0);
  const [drink, setDrink] = useState<string | null>(null);
  const [extras, setExtras] = useState(false);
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
          cafe_id: params.cafe_id,
          place_id: params.cafe_id ? undefined : params.place_id,
          rating: value,
          drink,
          note: note.trim() || undefined,
          photo: photoId,
        }),
      });
      router.replace(`/calificar/listo?cafe=${res.checkin.cafe.id}&n=${res.cafes_count}`);
    } catch (e) {
      setError(e instanceof Error ? e.message : "No se pudo publicar");
      setBusy(false);
    }
  }

  if (!params.cafe_id && !params.place_id) {
    return (
      <main className="page flow">
        <p>Elige primero una cafetería.</p>
        <Link href="/calificar" className="btn">
          Elegir cafetería
        </Link>
      </main>
    );
  }

  return (
    <main className="page flow" style={{ gap: 24 }}>
      <Link href="/calificar" className="link-btn">
        ‹ Cambiar cafetería
      </Link>
      <div style={{ display: "flex", flexDirection: "column", gap: 6 }}>
        <h1 className="title">{params.name}</h1>
        {params.address && <span className="muted small">{params.address}</span>}
      </div>

      <section className="card" style={{ alignItems: "center", padding: "24px 12px", gap: 12 }}>
        <span style={{ fontFamily: "var(--display)", fontSize: 96, lineHeight: 0.9, fontWeight: 800, letterSpacing: "-0.05em", color: "var(--star)" }}>
          {value ? value.toFixed(1) : "—"}
        </span>
        <span style={{ fontFamily: "var(--display)", fontSize: 24, fontWeight: 800 }}>{value ? WORDS[Math.ceil(value)] : "¿Qué tal estuvo?"}</span>
        <StarPicker value={value} onChange={setValue} />
        <span className="muted small">Toca o arrastra. Se vale media estrella.</span>
      </section>

      <section style={{ display: "flex", flexDirection: "column", gap: 10 }}>
        <span style={{ fontSize: 14, fontWeight: 600 }}>
          ¿Qué tomaste? <span className="muted" style={{ fontWeight: 400 }}>(opcional)</span>
        </span>
        <div className="chips">
          {DRINKS.map((d) => (
            <button key={d} type="button" className="chip" aria-pressed={drink === d} onClick={() => setDrink(drink === d ? null : d)}>
              {d}
            </button>
          ))}
        </div>
      </section>

      {extras ? (
        <section style={{ display: "flex", flexDirection: "column", gap: 12 }}>
          <label className="field">
            Nota
            <textarea className="input" maxLength={500} value={note} onChange={(e) => setNote(e.target.value)} placeholder="¿Qué te gustó?" />
          </label>
          <label className="field">
            Foto
            <input type="file" accept="image/*" onChange={(e) => setPhoto(e.target.files?.[0] ?? null)} />
          </label>
        </section>
      ) : (
        <button type="button" className="link-btn" onClick={() => setExtras(true)}>
          + Agregar nota o foto
        </button>
      )}

      {error && <p className="error">{error}</p>}
      <button className="btn" style={{ marginTop: "auto" }} disabled={!value || busy} onClick={publish}>
        {busy ? "Publicando…" : "Publicar"}
      </button>
    </main>
  );
}
