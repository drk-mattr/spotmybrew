import Link from "next/link";
import { getToken } from "@/lib/api";
import { BRAND, HOME, TAGLINE } from "@/lib/copy";
import TabBar from "@/components/TabBar";

// Lugares y perfiles se pueden ver sin sesión. Con sesión, la barra de siempre; sin sesión, una invitación a entrar.
export default async function PublicLayout({ children }: { children: React.ReactNode }) {
  const loggedIn = Boolean(await getToken());

  return (
    <>
      {children}
      {loggedIn ? (
        <TabBar />
      ) : (
        <nav className="guestbar" aria-label={BRAND}>
          <Link href="/" className="brand">
            <span className="brand-dot" aria-hidden="true" />
            <span className="brand-text">
              <span className="brand-name">{BRAND}</span>
              <span className="brand-tag">{TAGLINE}</span>
            </span>
          </Link>
          <Link href="/entrar" className="head-btn">
            {HOME.enter}
          </Link>
        </nav>
      )}
    </>
  );
}
