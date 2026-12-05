import { notFound } from "next/navigation";
import ChatPane from "@/components/chat/ChatPane";

export default async function ConversacionPage({ params }: { params: Promise<{ id: string }> }) {
  const { id } = await params;
  if (!/^\d+$/.test(id)) notFound();
  return <ChatPane key={id} id={Number(id)} />;
}
