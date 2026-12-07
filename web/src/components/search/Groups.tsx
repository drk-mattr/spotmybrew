"use client";

import Link from "next/link";
import { usePathname, useRouter } from "next/navigation";
import { useState } from "react";
import { useT } from "@/i18n/client";
import { distance } from "@/lib/format";
import { KIND, kindLabel, kindOf } from "@/lib/kinds";
import { loginHref } from "@/lib/links";
import { addFromPlace, type PlaceHit } from "@/lib/search";
import type { User } from "@/lib/types";
import Avatar from "../Avatar";
import LockBadge from "../people/LockBadge";
import KindIcon from "../KindIcon";
import { Plus } from "../Icons";
import { toast } from "../safety/Toaster";

// Grupo PERSONAS de las búsquedas (header, mapa, /buscar): avatar, nombre, @usuario y "Te sigue".
export function PeopleGroup({ people, onNavigate, seeAll }: { people: Pick<User, "id" | "username" | "display_name" | "avatar_url" | "follows_you" | "private">[]; onNavigate?: () => void; seeAll?: string }) {
  const t = useT();
  if (people.length === 0) return null;
  return (
    <section aria-label={t("home.groupPeople")} className="sr-group">
      <span className="eyebrow group-title">{t("home.groupPeople")}</span>
      <ul className="sr-list">
        {people.map((u) => (
          <li key={u.id}>
            <Link href={`/u/${u.username}`} className="sr-person" onClick={onNavigate}>
              <Avatar user={u} size={38} />
              <span className="sr-main">
                <span className="sr-name">
                  {u.display_name || `@${u.username}`}
                  {u.private && <LockBadge size={12} />}
                  {u.follows_you && <span className="sr-badge">{t("people.followsYou")}</span>}
                </span>
                <span className="sr-sub">@{u.username}</span>
              </span>
            </Link>
          </li>
        ))}
      </ul>
      {seeAll && (
        <Link href={seeAll} className="sr-more" onClick={onNavigate}>
          {t("people.seeAll")} →
        </Link>
      )}
    </section>
  );
}

// Grupo EN GOOGLE MAPS: lugares que aún no tenemos. Con sesión, un toque lo agrega y abre su ficha;
// sin sesión, se abre una tarjeta con "Entra para agregarlo y calificarlo".
export function GoogleGroup({ items, loading, loggedIn, onNavigate, addHref }: { items: PlaceHit[] | null; loading?: boolean; loggedIn: boolean; onNavigate?: () => void; addHref?: string | null }) {
  const t = useT();
  const router = useRouter();
  const pathname = usePathname();
  const [busy, setBusy] = useState<string | null>(null);
  const [preview, setPreview] = useState<string | null>(null);
  const here = typeof window !== "undefined" ? window.location.pathname + window.location.search : pathname;
  const manual = addHref === undefined ? (loggedIn ? "/calificar" : loginHref("/calificar")) : addHref;

  async function pick(p: PlaceHit) {
    if (!p.place_id) return;
    if (!loggedIn) return setPreview((v) => (v === p.place_id ? null : p.place_id));
    setBusy(p.place_id);
    try {
      const cafe = await addFromPlace(p.place_id);
      onNavigate?.();
      router.push(`/cafeterias/${cafe.id}`);
      toast(t("google.added", { name: cafe.name }));
    } catch (e) {
      toast(e instanceof Error && e.message ? e.message : t("google.failed"));
    } finally {
      setBusy(null);
    }
  }

  const list = items ?? [];
  if (!loading && list.length === 0 && !manual) return null;
  return (
    <section aria-label={t("google.title")} className="sr-group">
      {(loading || list.length > 0) && <span className="eyebrow group-title">{t("google.title")}</span>}
      {loading && list.length === 0 ? (
        <p className="sr-note">{t("google.searching")}</p>
      ) : (
        list.length > 0 && (
          <ul className="sr-list">
            {list.map((p) => {
              const kind = kindOf(p.kind);
              const open = preview === p.place_id;
              return (
                <li key={p.place_id} className="sr-google" data-open={open || undefined} style={{ ["--k" as string]: KIND[kind].color }}>
                  <button type="button" className="sr-place" onClick={() => pick(p)} disabled={busy != null} aria-expanded={loggedIn ? undefined : open}>
                    <span className="sr-icon">
                      <KindIcon kind={kind} size={18} width={2.2} />
                    </span>
                    <span className="sr-main">
                      <span className="sr-name">{p.name}</span>
                      <span className="sr-sub">{[kindLabel(t, kind), p.address, distance(p.distance_m)].filter(Boolean).join(" · ")}</span>
                    </span>
                    <span className="sr-add">
                      {busy === p.place_id ? (
                        t("google.adding")
                      ) : (
                        <>
                          <Plus size={14} width={2.6} />
                          {t("google.add")}
                        </>
                      )}
                    </span>
                  </button>
                  {open && (
                    <div className="sr-preview">
                      <b>{p.name}</b>
                      {p.address && <span>{p.address}</span>}
                      <span className="sr-preview-note">{t("google.preview")}</span>
                      <Link href={loginHref(here)} className="head-btn" onClick={onNavigate}>
                        {t("google.loginToAdd")}
                      </Link>
                    </div>
                  )}
                </li>
              );
            })}
          </ul>
        )
      )}
      {manual && (
        <Link href={manual} className="sr-manual" onClick={onNavigate}>
          <Plus size={15} width={2.4} />
          {t("google.notHere")}
        </Link>
      )}
    </section>
  );
}
