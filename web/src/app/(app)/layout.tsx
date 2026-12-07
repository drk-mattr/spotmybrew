import { redirect } from "next/navigation";
import { getToken } from "@/lib/api";
import SiteFooter from "@/components/SiteFooter";
import SiteHeader from "@/components/SiteHeader";
import TabBar from "@/components/TabBar";
import { getViewer } from "@/lib/viewer";

export default async function AppLayout({ children }: { children: React.ReactNode }) {
  if (!(await getToken())) redirect("/entrar");

  return (
    <>
      <SiteHeader />
      {children}
      <SiteFooter />
      <TabBar username={(await getViewer())?.username} />
    </>
  );
}
