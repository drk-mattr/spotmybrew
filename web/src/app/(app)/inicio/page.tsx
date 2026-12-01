import Link from "next/link";
import { api } from "@/lib/api";
import type { Checkin, Me, Page } from "@/lib/types";
import CheckinCard from "@/components/CheckinCard";

export default async function InicioPage({ searchParams }: { searchParams: Promise<{ tab?: string; before?: string }> }) {
  const { tab: requested, before } = await searchParams;
  const me = await api<Me>("/v1/me");
  // Si todavía no sigues a nadie, el feed abre en Tijuana para que nunca se vea vacío.
  const tab = requested ?? (me.following_count > 0 ? "amigos" : "tijuana");
  const scope = tab === "amigos" ? "friends" : "city";
  const qs = new URLSearchParams({ scope, ...(before ? { before } : {}) });
  const feed = await api<Page<Checkin>>(`/v1/feed?${qs}`);

  return (
    <main className="page">
      <h1 className="title">Inicio</h1>
      <nav className="segmented" aria-label="Feed">
        <Link href="/inicio?tab=amigos" aria-current={tab === "amigos" ? "page" : undefined}>
          Amigos
        </Link>
        <Link href="/inicio?tab=tijuana" aria-current={tab === "tijuana" ? "page" : undefined}>
          Tijuana
        </Link>
      </nav>

      {feed.items.length === 0 ? (
        <div className="empty">
          {tab === "amigos" ? (
            <>
              <p>Aún no hay check-ins de la gente que sigues.</p>
              <Link href="/inicio?tab=tijuana">Ver lo que pasa en Tijuana</Link>
            </>
          ) : (
            <>
              <p>Nadie ha calificado todavía. ¡Sé el primero!</p>
              <Link href="/calificar" className="btn" style={{ marginTop: 12 }}>
                Calificar una cafetería
              </Link>
            </>
          )}
        </div>
      ) : (
        feed.items.map((c) => <CheckinCard key={c.id} checkin={c} />)
      )}

      {feed.next_before && (
        <Link className="btn secondary" href={`/inicio?tab=${tab}&before=${feed.next_before}`}>
          Ver más
        </Link>
      )}
    </main>
  );
}
