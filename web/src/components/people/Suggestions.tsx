"use client";

import Link from "next/link";
import { useEffect, useState } from "react";
import { clientApi, readLoc } from "@/lib/client";
import { useT } from "@/i18n/client";
import type { T } from "@/i18n/translate";
import { followStatusOf, type Suggestion, type User } from "@/lib/types";
import Avatar from "../Avatar";
import { Close } from "../Icons";
import { toast } from "../safety/Toaster";
import LockBadge from "./LockBadge";
import { FollowToggle } from "./PersonRow";
import styles from "./People.module.css";

// "Lo siguen @ana y 3 más" · "Calificó en lugares donde tú has estado" · "Cerca de ti" · "Popular en SpotMyBrew".
export function reasonText(t: T, s: Suggestion) {
  switch (s.reason) {
    case "friends_of_friends": {
      const first = s.mutuals?.find((m) => m.username)?.username;
      const total = Math.max(s.mutuals_count ?? 0, s.mutuals?.length ?? 0);
      if (!first) return t("suggest.reasonFriendsGeneric");
      return total > 1 ? t("suggest.reasonFriendsMore", { user: first, count: total - 1 }) : t("suggest.reasonFriendsOne", { user: first });
    }
    case "same_places":
      return t("suggest.reasonSamePlaces");
    case "nearby":
      return t("suggest.reasonNearby");
    default:
      return t("suggest.reasonPopular");
  }
}

// Pide GET /v1/suggestions con la ubicación aproximada (si la hay). Si el API falla, no se muestra nada.
function useSuggestions(limit: number) {
  const [items, setItems] = useState<Suggestion[] | null>(null);
  const [failed, setFailed] = useState(false);

  useEffect(() => {
    let alive = true;
    const loc = readLoc();
    const qs = new URLSearchParams({ limit: String(limit), ...(loc ? { lat: String(loc.lat), lng: String(loc.lng) } : {}) });
    clientApi<{ items: Suggestion[] }>(`/suggestions?${qs}`)
      .then((r) => alive && setItems((r.items ?? []).filter((s) => s.user?.username)))
      .catch(() => alive && setFailed(true));
    return () => {
      alive = false;
    };
  }, [limit]);

  // ✕: la sugerencia sale al momento; si el API falla, regresa a su lugar.
  async function dismiss(s: Suggestion, t: T) {
    let at = -1;
    setItems((list) => {
      at = list?.findIndex((x) => x.user.id === s.user.id) ?? -1;
      return list?.filter((x) => x.user.id !== s.user.id) ?? null;
    });
    try {
      await clientApi(`/suggestions/${encodeURIComponent(s.user.username!)}/dismiss`, { method: "POST" });
    } catch (e) {
      setItems((list) => {
        const back = [...(list ?? [])];
        back.splice(at < 0 ? back.length : Math.min(at, back.length), 0, s);
        return back;
      });
      toast(e instanceof Error && e.message ? e.message : t("common.tryAgain"));
    }
  }

  const follow = (id: number, p: Pick<User, "following" | "follow_status">) =>
    setItems((list) => list?.map((x) => (x.user.id === id ? { ...x, user: { ...x.user, following: p.following, follow_status: p.follow_status } } : x)) ?? null);

  return { items, failed, dismiss, follow };
}

// Carrusel "Sugerencias para ti" del feed: tarjetas con avatar, nombre, razón, Seguir y ✕.
export function SuggestionsCarousel() {
  const t = useT();
  const { items, dismiss, follow } = useSuggestions(20);
  if (!items || items.length === 0) return null;

  return (
    <section className={styles.suggest} aria-label={t("suggest.title")}>
      <div className={styles.suggestHead}>
        <span className="eyebrow">{t("suggest.title")}</span>
        <Link href="/buscar?tab=personas">{t("suggest.seeAll")}</Link>
      </div>
      <ul className={styles.suggestRow}>
        {items.map((s) => {
          const u = s.user;
          const name = u.display_name || u.username;
          return (
            <li key={u.id} className={styles.suggestCard}>
              <button type="button" className={styles.suggestX} onClick={() => dismiss(s, t)} aria-label={t("suggest.dismiss", { user: u.username! })}>
                <Close size={14} />
              </button>
              <Link href={`/u/${u.username}`} className={styles.suggestWho}>
                <Avatar user={u} size={64} />
                <b>
                  {name}
                  {u.private && <LockBadge size={12} />}
                </b>
                <span className={styles.suggestHandle}>@{u.username}</span>
                <span className={styles.suggestWhy}>{reasonText(t, s)}</span>
              </Link>
              <FollowToggle key={followStatusOf(u)} person={u} onChange={(p) => follow(u.id, p)} />
            </li>
          );
        })}
      </ul>
    </section>
  );
}

// Lista completa de sugerencias (Buscar personas con la caja vacía). Si el API falla, no sale nada.
export function SuggestionsList() {
  const t = useT();
  const { items, failed, dismiss, follow } = useSuggestions(30);
  if (failed) return null;

  return (
    <div className="list" style={{ gap: 12 }}>
      <span className="eyebrow">{t("suggest.titleCaps")}</span>
      <div className="people-card">
        {!items ? (
          <p className={styles.note}>{t("common.loading")}</p>
        ) : items.length === 0 ? (
          <p className={styles.note}>{t("suggest.empty")}</p>
        ) : (
          <ul className={`${styles.list} people-results`}>
            {items.map((s) => {
              const u = s.user;
              return (
                <li key={u.id} className={styles.row}>
                  <Link href={`/u/${u.username}`} className={styles.main}>
                    <Avatar user={u} size={44} />
                    <span className={styles.text}>
                      <span className={styles.name}>
                        {u.display_name || u.username}
                        {u.private && <LockBadge />}
                      </span>
                      <span className={styles.handle}>@{u.username}</span>
                      <span className={styles.why}>{reasonText(t, s)}</span>
                    </span>
                  </Link>
                  <FollowToggle key={followStatusOf(u)} person={u} onChange={(p) => follow(u.id, p)} />
                  <button type="button" className={styles.dismiss} onClick={() => dismiss(s, t)} aria-label={t("suggest.dismiss", { user: u.username! })}>
                    <Close size={16} />
                  </button>
                </li>
              );
            })}
          </ul>
        )}
      </div>
    </div>
  );
}
