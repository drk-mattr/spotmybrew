import { notFound } from "next/navigation";
import { getViewer } from "@/lib/viewer";
import Users from "@/components/admin/Users";

export default async function AdminUsersPage() {
  const viewer = await getViewer();
  if (!viewer?.admin) notFound();
  return <Users meId={viewer.id} />;
}
