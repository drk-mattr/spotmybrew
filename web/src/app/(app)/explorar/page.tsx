import Link from "next/link";
import { api } from "@/lib/api";
import type { Cafe } from "@/lib/types";
import CafeRow from "@/components/CafeRow";
import Cerca from "./Cerca";

export default async function ExplorarPage({ searchParams }: { searchParams: Promise<{ tab?: string }> }) {
  const { tab = "top" } = await searchParams;
  const top = tab === "top" ? await api<{ items: Cafe[] }>("/v1/cafes/top") : null;

  return (
    <main className="page">
      <h1 className="title">Explorar</h1>
      <nav className="segmented" aria-label="Explorar">
        <Link href="/explorar?tab=top" aria-current={tab === "top" ? "page" : undefined}>
          Top Tijuana
        </Link>
        <Link href="/explorar?tab=cerca" aria-current={tab === "cerca" ? "page" : undefined}>
          Cerca de ti
        </Link>
      </nav>

      {top ? (
        <>
          {top.items.length === 0 && <p className="empty">Todavía no hay cafeterías calificadas.</p>}
          {top.items.map((cafe, i) => (
            <CafeRow key={cafe.id} cafe={cafe} rank={i + 1} />
          ))}
          {top.items.length > 0 && (
            <p className="muted small" style={{ lineHeight: 1.5 }}>
              El ranking pondera el número de calificaciones: una cafetería con una sola de 5 no le gana a una con muchas de 4.6.
            </p>
          )}
        </>
      ) : (
        <Cerca />
      )}
    </main>
  );
}
