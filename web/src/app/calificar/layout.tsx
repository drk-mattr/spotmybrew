import { redirect } from "next/navigation";
import { getToken } from "@/lib/api";

export default async function CalificarLayout({ children }: { children: React.ReactNode }) {
  if (!(await getToken())) redirect("/entrar");
  return children;
}
