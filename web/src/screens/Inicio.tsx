import Link from "next/link";
import { getT } from "@/i18n/server";
import type { FeedPage, MapCafe, Me } from "@/lib/types";
import FeedList from "@/components/FeedList";
import TopPlaces from "@/components/TopPlaces";
import { SuggestionsCarousel } from "@/components/people/Suggestions";

// Feed "Para ti": columna central y, en escritorio, barra lateral con lo mejor de la ciudad y un mapa chico.
// `query`: parámetros del feed (scope=for_you, lat, lng) para pedir las páginas siguientes.
export default async function Inicio({ me, feed, query = "scope=for_you", top = [], area }: { me: Me; feed: FeedPage; query?: string; top?: MapCafe[]; area?: string | null }) {
  const t = await getT();
  const name = me.display_name || me.username;

  return (
    <div className="wrap two-col feed-layout">
      <main className="col-main">
        <div className="page" style={{ gap: 18 }}>
          <div className="greet">
            <div style={{ display: "flex", flexDirection: "column", gap: 4, minWidth: 0 }}>
              {name && <span style={{ fontSize: 14, color: "var(--muted)" }}>{t("feed.hello", { name })}</span>}
              <h1 className="h1 page-title">{t("feed.title")}</h1>
            </div>
          </div>
          <span className="eyebrow">{t("feed.forYou")}</span>
        </div>

        {feed.items.length === 0 ? (
          <div className="feed">
            <SuggestionsCarousel />
            <div className="empty">
              <p className="friends-empty-title">{t("feed.empty")}</p>
              <p>{me.following_count > 0 ? t("feed.emptyHint") : t("feed.emptyHintNoFollows")}</p>
              <div style={{ display: "flex", gap: 10, flexWrap: "wrap", justifyContent: "center" }}>
                <Link href="/calificar" className="pill on">
                  {t("feed.rateCta")}
                </Link>
                <Link href="/buscar?tab=personas" className="pill">
                  {t("feed.findPeople")}
                </Link>
              </div>
            </div>
          </div>
        ) : (
          <FeedList initial={feed} query={query} viewerId={me.id} admin={Boolean(me.admin)} suggestAt={me.following_count < 3 ? 0 : 3} />
        )}
      </main>
      <aside className="col-side">
        <TopPlaces items={top} area={area} />
        <Link href="/calificar" className="side-cta">
          <span className="d">{t("feed.sideTitle")}</span>
          <span>{t("feed.sideText")}</span>
        </Link>
      </aside>
    </div>
  );
}
