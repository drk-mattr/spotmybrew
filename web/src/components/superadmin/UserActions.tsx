"use client";

import { useT } from "@/i18n/client";
import { clientApi } from "@/lib/client";
import type { SuperRow } from "@/lib/types";
import { toast } from "../safety/Toaster";
import type { Ask } from "./useConfirm";
import admin from "../admin/Admin.module.css";

// Acciones sobre un usuario: dar/quitar admin, banear/desbanear, push de prueba y borrar. Todas piden confirmación.
// Ban y borrar usan los endpoints de /v1/admin (por @usuario); admin y push los de /v1/superadmin (por id).
export default function UserActions({
  user,
  ask,
  onChange,
  onDeleted,
  compact = false,
}: {
  user: SuperRow;
  ask: (a: Ask) => void;
  onChange: (patch: Partial<SuperRow>) => void;
  onDeleted?: () => void;
  compact?: boolean;
}) {
  const t = useT();
  const id = user.id;
  const username = typeof user.username === "string" ? user.username : null;
  const who = username ? `@${username}` : `#${id}`;
  const isSuper = Boolean(user.superadmin);
  const isAdmin = Boolean(user.admin);
  const banned = Boolean(user.banned_at);
  const cls = (extra = "") => `${admin.btn} ${extra}`;

  const toggleAdmin = () =>
    ask({
      title: isAdmin ? t("superadmin.removeAdminTitle", { who }) : t("superadmin.makeAdminTitle", { who }),
      lead: isAdmin ? t("superadmin.removeAdminLead") : t("superadmin.makeAdminLead"),
      action: isAdmin ? t("superadmin.removeAdmin") : t("superadmin.makeAdmin"),
      danger: isAdmin,
      run: async () => {
        await clientApi(`/superadmin/users/${id}/admin`, { method: isAdmin ? "DELETE" : "POST" });
        onChange({ admin: !isAdmin });
        toast(isAdmin ? t("superadmin.adminRemoved", { who }) : t("superadmin.adminGranted", { who }));
      },
    });

  const toggleBan = () =>
    username &&
    ask({
      title: banned ? t("superadmin.unbanTitle", { who }) : t("admin.banTitle", { user: username }),
      lead: banned ? undefined : t("admin.banLead"),
      action: banned ? t("admin.unban") : t("admin.ban"),
      danger: !banned,
      run: async () => {
        await clientApi(`/admin/users/${encodeURIComponent(username)}/ban`, { method: banned ? "DELETE" : "POST" });
        onChange({ banned_at: banned ? null : new Date().toISOString() });
        toast(banned ? t("admin.unbanned", { user: username }) : t("admin.banned", { user: username }));
      },
    });

  const pushTest = () =>
    ask({
      title: t("superadmin.pushTestTitle", { who }),
      lead: t("superadmin.pushTestLead"),
      action: t("superadmin.pushTest"),
      danger: false,
      run: async () => {
        await clientApi(`/superadmin/push_test`, { method: "POST", body: JSON.stringify({ user_id: id }) });
        toast(t("superadmin.pushTestSent", { who }));
      },
    });

  const remove = () =>
    username &&
    ask({
      title: t("admin.deleteUserTitle", { user: username }),
      lead: t("admin.deleteUserLead"),
      action: t("admin.deleteUser"),
      run: async () => {
        await clientApi(`/admin/users/${encodeURIComponent(username)}`, { method: "DELETE" });
        toast(t("admin.userDeleted", { user: username }));
        onDeleted?.();
      },
    });

  return (
    <>
      {!isSuper && (
        <button type="button" className={cls()} onClick={toggleAdmin}>
          {isAdmin ? t("superadmin.removeAdmin") : t("superadmin.makeAdmin")}
        </button>
      )}
      <button type="button" className={cls()} onClick={pushTest}>
        {t("superadmin.pushTest")}
      </button>
      {!isSuper && !isAdmin && username && (
        <>
          <button type="button" className={cls(banned ? "" : admin.danger)} onClick={toggleBan}>
            {banned ? t("admin.unban") : t("admin.ban")}
          </button>
          {!compact && (
            <button type="button" className={cls(admin.danger)} onClick={remove}>
              {t("admin.deleteUser")}
            </button>
          )}
        </>
      )}
    </>
  );
}
