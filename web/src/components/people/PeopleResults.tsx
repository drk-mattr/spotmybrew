"use client";

import { useState } from "react";
import { useT } from "@/i18n/client";
import { useGoogleSearch, type PlaceHit } from "@/lib/search";
import { readLoc } from "@/lib/client";
import type { Kind } from "@/lib/kinds";
import { GoogleGroup } from "../search/Groups";
import PersonRow, { type Person, type Viewer } from "./PersonRow";
import styles from "./People.module.css";

// Resultados de "Buscar personas" en /buscar: filas con seguir (optimista).
export default function PeopleResults({ people, viewer, query }: { people: Person[]; viewer: Viewer; query: string }) {
  const t = useT();
  const [items, setItems] = useState(people);
  if (items.length === 0) return <p className={styles.note}>{t("people.noPeople", { q: query })}</p>;
  return (
    <ul className={`${styles.list} people-results`}>
      {items.map((p) => (
        <PersonRow key={p.id} person={p} viewer={viewer} onChange={(n) => setItems((l) => l.map((x) => (x.id === n.id ? n : x)))} />
      ))}
    </ul>
  );
}

// Grupo EN GOOGLE MAPS de /buscar. Si el servidor ya lo trajo (`initial`) no se vuelve a pedir; si no, en el navegador (q ≥ 3).
export function GoogleResults({ query, kind, loggedIn, initial = null }: { query: string; kind: Kind | null; loggedIn: boolean; initial?: PlaceHit[] | null }) {
  const [pos] = useState(readLoc);
  const google = useGoogleSearch(initial ? "" : query, { kind, pos });
  const items = initial ?? google.data;
  return <GoogleGroup items={items} loading={google.loading && !items} loggedIn={loggedIn} />;
}
