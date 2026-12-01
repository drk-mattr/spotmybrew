import { redirect } from "next/navigation";
import { getToken } from "@/lib/api";
import TabBar from "@/components/TabBar";

export default async function AppLayout({ children }: { children: React.ReactNode }) {
  if (!(await getToken())) redirect("/entrar");

  return (
    <>
      {children}
      <TabBar />
    </>
  );
}
