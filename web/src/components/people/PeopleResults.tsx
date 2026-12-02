"use client";

import { useState } from "react";
import { PEOPLE } from "@/lib/copy";
import { useGoogleSearch } from "@/lib/search";
import { readLoc } from "@/lib/client";
import type { Kind } from "@/lib/kinds";
import { GoogleGroup } from "../search/Groups";
import PersonRow, { type Person, type Viewer } from "./PersonRow";
import styles from "./People.module.css";

// Resultados de "Buscar personas" en /buscar: filas con seguir (optimista).
export default function PeopleResults({ people, viewer, query }: { people: Person[]; viewer: Viewer; query: string }) {
  const [items, setItems] = useState(people);
  if (items.length === 0) return <p className={styles.note}>{PEOPLE.noPeople(query)}</p>;
  return (
    <ul className={`${styles.list} people-results`}>
      {items.map((p) => (
        <PersonRow key={p.id} person={p} viewer={viewer} onChange={(n) => setItems((l) => l.map((x) => (x.id === n.id ? n : x)))} />
      ))}
    </ul>
  );
}

// Grupo EN GOOGLE MAPS de /buscar (se pide en el navegador: q ≥ 3 y con caché del API).
export function GoogleResults({ query, kind, loggedIn }: { query: string; kind: Kind | null; loggedIn: boolean }) {
  const [pos] = useState(readLoc);
  const google = useGoogleSearch(query, { kind, pos });
  return <GoogleGroup items={google.data} loading={google.loading && !google.data} loggedIn={loggedIn} />;
}
