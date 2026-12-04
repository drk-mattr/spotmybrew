import { notFound } from "next/navigation";
import { getT } from "@/i18n/server";
import { publicApi } from "@/lib/api";
import type { SuperUserDetail } from "@/lib/types";
import { getViewer } from "@/lib/viewer";
import UserDetail from "@/components/superadmin/UserDetail";
import styles from "@/components/superadmin/Super.module.css";

// Detalle de un usuario para el superadmin (GET /v1/superadmin/users/:id).
export default async function SuperUserPage({ params }: { params: Promise<{ id: string }> }) {
  if (!(await getViewer())?.superadmin) notFound();
  const { id } = await params;
  if (!/^\d+$/.test(id)) notFound();
  const t = await getT();
  const detail = await publicApi<SuperUserDetail>(`/v1/superadmin/users/${id}`);
  if (!detail) return <p className={styles.empty} role="alert">{t("superadmin.userUnavailable")}</p>;
  return <UserDetail key={id} detail={detail} />;
}
