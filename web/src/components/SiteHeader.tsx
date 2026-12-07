import Link from "next/link";
import { getViewer, toViewer } from "@/lib/viewer";
import { BRAND, TAGLINE } from "@/lib/copy";
import { getT } from "@/i18n/server";
import { Plus } from "./Icons";
import SiteSearch from "./search/SiteSearch";
import NotificationBell from "./NotificationBell";
import MessagesButton from "./chat/MessagesButton";
import SiteNav from "./SiteNav";
import BrandLogo from "./BrandLogo";
import UserMenu from "./UserMenu";
import ScrollTopLink from "./ScrollTopLink";

// Barra superior del sitio: marca, navegación, búsqueda y sesión. En móvil queda solo marca y sesión
// (la navegación va en la píldora de abajo). `onMap`: en la portada móvil el mapa trae su propio encabezado.
export default async function SiteHeader({ onMap = false, query = "" }: { onMap?: boolean; query?: string }) {
  const viewer = toViewer(await getViewer());
  const t = await getT();

  return (
    <header className={onMap ? "site-header on-map" : "site-header"}>
      <div className="site-header-in">
        {/* Estando en el feed, el logo sube hasta arriba y lo recarga (contrato v10); si no, lleva al mapa. */}
        <ScrollTopLink scope="feed" href="/" className="brand" aria-label={t("nav.brandHome", { brand: BRAND })}>
          <BrandLogo size={40} className="brand-logo" decorative eager />
          <span className="brand-text">
            <span className="brand-name">{BRAND}</span>
            <span className="brand-tag">{TAGLINE}</span>
          </span>
        </ScrollTopLink>
        <SiteNav loggedIn={Boolean(viewer)} />
        <SiteSearch initial={query} loggedIn={Boolean(viewer)} />
        <div className="site-actions">
          {viewer ? (
            <>
              <Link href="/calificar" className="head-btn rate-btn">
                <Plus size={16} width={2.6} />
                <span>{t("nav.rate")}</span>
              </Link>
              <MessagesButton initial={viewer.unreadMessages} />
              <NotificationBell initial={viewer.unread} />
              <UserMenu viewer={viewer} />
            </>
          ) : (
            <Link href="/entrar" className="head-btn">
              {t("home.enter")}
            </Link>
          )}
        </div>
      </div>
    </header>
  );
}
