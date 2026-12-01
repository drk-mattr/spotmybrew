import Link from "next/link";
import type { Checkin, Me, Page } from "@/lib/types";
import Avatar from "@/components/Avatar";
import FeedCard from "@/components/FeedCard";

export type FeedTab = "amigos" | "tijuana";

export default function Inicio({ me, tab, feed }: { me: Me; tab: FeedTab; feed: Page<Checkin> }) {
  const name = me.display_name || me.username;

  return (
    <main>
      <div className="page" style={{ gap: 18 }}>
        <div className="greet">
          <div style={{ display: "flex", flexDirection: "column", gap: 4, minWidth: 0 }}>
            <Link href="/" className="app-brand" aria-label="SpotMyBrew, ver el mapa">
              <span className="app-brand-dot" aria-hidden="true" />
              SpotMyBrew
            </Link>
            {name && <span style={{ fontSize: 14, color: "var(--muted)" }}>Hola, {name}</span>}
            <h1 className="h1" style={{ fontSize: 34, letterSpacing: "-0.03em" }}>
              ¿Qué tomamos hoy?
            </h1>
          </div>
          <Link href="/perfil" aria-label="Tu perfil" style={{ textDecoration: "none" }}>
            <Avatar user={me} size={44} accent />
          </Link>
        </div>
        <nav className="pills" aria-label="Feed">
          <Link href="/inicio?tab=amigos" aria-current={tab === "amigos" ? "page" : undefined}>
            Amigos
          </Link>
          <Link href="/inicio?tab=tijuana" aria-current={tab === "tijuana" ? "page" : undefined}>
            Tijuana
          </Link>
        </nav>
      </div>

      <div className="feed">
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
                <Link href="/calificar" className="btn">
                  Calificar un lugar
                </Link>
              </>
            )}
          </div>
        ) : (
          feed.items.map((c) => <FeedCard key={c.id} checkin={c} />)
        )}

        {feed.next_before && (
          <Link className="btn dark" href={`/inicio?tab=${tab}&before=${feed.next_before}`}>
            Ver más
          </Link>
        )}
      </div>
    </main>
  );
}
