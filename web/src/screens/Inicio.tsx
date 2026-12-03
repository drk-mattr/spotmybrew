import Link from "next/link";
import type { Checkin, MapCafe, Me, Page } from "@/lib/types";
import FeedCard from "@/components/FeedCard";
import TopPlaces from "@/components/TopPlaces";
import { FRIENDS } from "@/lib/copy";

export type FeedTab = "amigos" | "cerca";

// Feed: columna central y, en escritorio, barra lateral con lo mejor de la ciudad y un mapa chico.
export default function Inicio({ me, tab, feed, top = [], area }: { me: Me; tab: FeedTab; feed: Page<Checkin>; top?: MapCafe[]; area?: string | null }) {
  const name = me.display_name || me.username;

  return (
    <div className="wrap two-col feed-layout">
    <main className="col-main">
      <div className="page" style={{ gap: 18 }}>
        <div className="greet">
          <div style={{ display: "flex", flexDirection: "column", gap: 4, minWidth: 0 }}>
            {name && <span style={{ fontSize: 14, color: "var(--muted)" }}>Hola, {name}</span>}
            <h1 className="h1 page-title">¿Qué tomamos hoy?</h1>
          </div>
        </div>
        <nav className="pills" aria-label="Feed">
          <Link href="/inicio?tab=amigos" aria-current={tab === "amigos" ? "page" : undefined}>
            Amigos
          </Link>
          <Link href="/inicio?tab=cerca" aria-current={tab === "cerca" ? "page" : undefined}>
            Cerca
          </Link>
        </nav>
      </div>

      <div className="feed">
        {feed.items.length === 0 ? (
          <div className="empty">
            {tab === "amigos" ? (
              <>
                <p className="friends-empty-title">{FRIENDS.empty}</p>
                <p>{FRIENDS.emptyHint}</p>
                <Link href="/inicio?tab=cerca" className="pill on">
                  {FRIENDS.emptyCta}
                </Link>
              </>
            ) : (
              <>
                <p>Nadie ha calificado todavía. ¡Sé el primero!</p>
                <Link href="/calificar" className="btn">
                  Calificar un lugar
                </Link>
              </>
            )}
          </div>
        ) : (
          feed.items.map((c) => <FeedCard key={c.id} checkin={c} viewerId={me.id} admin={Boolean(me.admin)} />)
        )}

        {feed.next_before && (
          <Link className="btn dark" href={`/inicio?tab=${tab}&before=${feed.next_before}`}>
            Ver más
          </Link>
        )}
      </div>
    </main>
    <aside className="col-side">
      <TopPlaces items={top} area={area} />
      <Link href="/calificar" className="side-cta">
        <span className="d">¿Dónde estás?</span>
        <span>Califica lo que te tomaste en 4 taps.</span>
      </Link>
    </aside>
    </div>
  );
}
