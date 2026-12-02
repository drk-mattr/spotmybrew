import type { Metadata } from "next";
import Seguidores from "@/screens/Seguidores";

export async function generateMetadata({ params }: { params: Promise<{ username: string }> }): Promise<Metadata> {
  const { username } = await params;
  return { title: `Seguidores de @${username}`, robots: { index: false } };
}

export default async function Page({ params }: { params: Promise<{ username: string }> }) {
  const { username } = await params;
  return <Seguidores username={username} list="seguidores" />;
}
