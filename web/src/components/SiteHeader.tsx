import Link from "next/link";
import { getViewer, toViewer } from "@/lib/viewer";
import { BRAND, HOME, TAGLINE } from "@/lib/copy";
import { Plus, Search } from "./Icons";
import NotificationBell from "./NotificationBell";
import SiteNav from "./SiteNav";
import UserMenu from "./UserMenu";

// Barra superior del sitio: marca, navegación, búsqueda y sesión. En móvil queda solo marca y sesión
// (la navegación va en la píldora de abajo). `onMap`: en la portada móvil el mapa trae su propio encabezado.
export default async function SiteHeader({ onMap = false, query = "" }: { onMap?: boolean; query?: string }) {
  const viewer = toViewer(await getViewer());

  return (
    <header className={onMap ? "site-header on-map" : "site-header"}>
      <div className="site-header-in">
        <Link href="/" className="brand" aria-label={`${BRAND}, ir al mapa`}>
          <span className="brand-dot" aria-hidden="true" />
          <span className="brand-text">
            <span className="brand-name">{BRAND}</span>
            <span className="brand-tag">{TAGLINE}</span>
          </span>
        </Link>
        <SiteNav loggedIn={Boolean(viewer)} />
        <form action="/buscar" className="search site-search" role="search">
          <Search size={18} />
          <input type="search" name="q" defaultValue={query} placeholder={HOME.searchSite} aria-label={HOME.searchSite} />
        </form>
        <div className="site-actions">
          {viewer ? (
            <>
              <Link href="/calificar" className="head-btn rate-btn">
                <Plus size={16} width={2.6} />
                <span>Calificar</span>
              </Link>
              <NotificationBell initial={viewer.unread} />
              <UserMenu viewer={viewer} />
            </>
          ) : (
            <Link href="/entrar" className="head-btn">
              {HOME.enter}
            </Link>
          )}
        </div>
      </div>
    </header>
  );
}
