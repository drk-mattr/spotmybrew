import { redirect } from "next/navigation";
import { getToken } from "@/lib/api";

export default async function Home() {
  redirect((await getToken()) ? "/inicio" : "/entrar");
}
