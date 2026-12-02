import { getToken } from "@/lib/api";
import SiteFooter from "@/components/SiteFooter";
import SiteHeader from "@/components/SiteHeader";
import TabBar from "@/components/TabBar";

// Privacidad, términos y soporte: públicas, con el header y el pie del sitio.
export default async function LegalLayout({ children }: { children: React.ReactNode }) {
  const loggedIn = Boolean(await getToken());

  return (
    <>
      <SiteHeader />
      {children}
      <SiteFooter />
      {loggedIn && <TabBar />}
    </>
  );
}
