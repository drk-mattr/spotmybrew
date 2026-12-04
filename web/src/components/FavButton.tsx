"use client";

import { usePathname, useRouter } from "next/navigation";
import { useRef } from "react";
import { clientApi } from "@/lib/client";
import { useT } from "@/i18n/client";
import { loginHref } from "@/lib/links";
import { getToggle, setToggle, useToggle } from "@/lib/toggles";
import { Bookmark } from "./Icons";
import { toast } from "./safety/Toaster";

// Guardar un lugar o una bebida en favoritos (privados). Marcador, no corazón: el corazón es para likes.
// `variant`: "label" (botón con texto, ficha del lugar y tarjeta del mapa) o "icon" (discreto, en filas).
// Sin sesión lleva a entrar y regresa. Optimista: si el API falla, regresa al estado anterior.
export default function FavButton({
  type,
  id,
  favorited = false,
  loggedIn,
  variant = "icon",
  className,
}: {
  type: "cafe" | "drink";
  id: number;
  favorited?: boolean;
  loggedIn: boolean;
  variant?: "label" | "icon";
  className?: string;
}) {
  const router = useRouter();
  const t = useT();
  const pathname = usePathname();
  const key = `${type}:${id}`;
  const { on } = useToggle(key, { on: favorited });
  const busy = useRef(false);

  async function toggle(e: React.MouseEvent) {
    // Las filas son links o botones: el marcador no debe abrirlos.
    e.preventDefault();
    e.stopPropagation();
    if (!loggedIn) return router.push(loginHref(typeof window !== "undefined" ? window.location.pathname + window.location.search : pathname));
    if (busy.current) return;
    busy.current = true;
    const before = getToggle(key) ?? { on: favorited };
    setToggle(key, { on: !before.on });
    try {
      const res = await clientApi<{ favorited: boolean }>(`/${type === "cafe" ? "cafes" : "drinks"}/${id}/favorite`, { method: before.on ? "DELETE" : "POST" });
      setToggle(key, { on: res.favorited });
    } catch (err) {
      setToggle(key, before);
      toast(err instanceof Error && err.message ? err.message : t("favs.failed"));
    } finally {
      busy.current = false;
    }
  }

  const label = on ? t("favs.saved") : t("favs.save");
  return (
    <button
      type="button"
      className={`fav fav-${variant}${className ? ` ${className}` : ""}`}
      data-on={on || undefined}
      onClick={toggle}
      aria-pressed={on}
      aria-label={variant === "icon" ? label : undefined}
      title={label}
    >
      <Bookmark size={variant === "label" ? 18 : 17} filled={on} width={2.1} />
      {variant === "label" && <span>{label}</span>}
    </button>
  );
}
