import { getToken } from "@/lib/api";
import SiteFooter from "@/components/SiteFooter";
import SiteHeader from "@/components/SiteHeader";
import TabBar from "@/components/TabBar";
import { getViewer } from "@/lib/viewer";

// Lugares y perfiles se pueden ver sin sesión. La píldora de navegación (solo móvil) es para quien ya entró.
export default async function PublicLayout({ children }: { children: React.ReactNode }) {
  const loggedIn = Boolean(await getToken());

  return (
    <>
      <SiteHeader />
      {children}
      <SiteFooter />
      {loggedIn && <TabBar username={(await getViewer())?.username} />}
    </>
  );
}
