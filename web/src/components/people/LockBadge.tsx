"use client";

import { useT } from "@/i18n/client";
import { Lock } from "../Icons";

// Candado junto al nombre de una cuenta privada (contrato v10) en listas, búsqueda y perfil.
export default function LockBadge({ size = 13 }: { size?: number }) {
  const t = useT();
  return (
    <span className="lock-badge" role="img" aria-label={t("people.privateAccount")} title={t("people.privateAccount")}>
      <Lock size={size} width={2.4} />
    </span>
  );
}
