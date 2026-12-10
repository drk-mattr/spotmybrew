"use client";

import Link from "next/link";
import { useRef, useState } from "react";
import { clientApi } from "@/lib/client";
import { useT } from "@/i18n/client";
import { KIND, KINDS, kindLabel, kindOf, type Kind } from "@/lib/kinds";
import { rating } from "@/lib/format";
import { usePlaceSearch } from "@/lib/search";
import type { Cafe, MapCafe } from "@/lib/types";
import { cafeHref } from "@/lib/links";
import KindIcon from "../KindIcon";
import { toast } from "../safety/Toaster";
import safety from "../safety/Safety.module.css";
import { useAsk } from "./useAsk";
import styles from "./Admin.module.css";

type Form = { name: string; address: string; kind: Kind; lat: string; lng: string };

// Lugares: busca con /v1/places/search (solo los nuestros), edita nombre/dirección/tipo/ubicación y borra.
export default function Places() {
  const t = useT();
  const [q, setQ] = useState("");
  const { ours, loading } = usePlaceSearch(q);
  const [edited, setEdited] = useState<Record<number, Partial<MapCafe>>>({});
  const [gone, setGone] = useState<Set<number>>(() => new Set());
  const [ask, dialog] = useAsk();
  const editRef = useRef<HTMLDialogElement>(null);
  const [editing, setEditing] = useState<MapCafe | null>(null);
  const [form, setForm] = useState<Form>({ name: "", address: "", kind: "coffee", lat: "", lng: "" });
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);

  const items = ours.filter((c) => !gone.has(c.id)).map((c) => ({ ...c, ...edited[c.id] }));

  function openEdit(c: MapCafe) {
    setEditing(c);
    setForm({ name: c.name, address: c.address ?? "", kind: kindOf(c.kind), lat: String(c.lat), lng: String(c.lng) });
    setError(null);
    editRef.current?.showModal();
  }

  async function save() {
    if (!editing) return;
    const lat = Number(form.lat);
    const lng = Number(form.lng);
    if (!Number.isFinite(lat) || !Number.isFinite(lng) || Math.abs(lat) > 90 || Math.abs(lng) > 180) return setError(t("adminUi.checkLatLng"));
    setBusy(true);
    setError(null);
    try {
      const cafe = await clientApi<Cafe>(`/admin/cafes/${editing.id}`, {
        method: "PATCH",
        body: JSON.stringify({ name: form.name.trim(), address: form.address.trim() || null, kind: form.kind, lat, lng }),
      });
      setEdited((s) => ({ ...s, [editing.id]: { name: cafe?.name ?? form.name, address: cafe?.address ?? form.address, kind: cafe?.kind ?? form.kind, lat, lng } }));
      editRef.current?.close();
      toast(t("owner.saved"));
    } catch (e) {
      setError(e instanceof Error ? e.message : t("common.tryAgain"));
    } finally {
      setBusy(false);
    }
  }

  function remove(c: MapCafe) {
    ask({
      title: t("admin.deletePlaceTitle", { name: c.name }),
      lead: t("admin.deletePlaceLead"),
      action: t("admin.deletePlace"),
      run: async () => {
        await clientApi(`/admin/cafes/${c.id}`, { method: "DELETE" });
        setGone((s) => new Set(s).add(c.id));
        toast(t("admin.placeDeleted", { name: c.name }));
      },
    });
  }

  const short = q.trim().length < 2;

  return (
    <>
      <div className={styles.bar}>
        <input className={styles.search} type="search" placeholder={t("admin.searchPlaces")} aria-label={t("admin.searchPlaces")} value={q} onChange={(e) => setQ(e.target.value)} />
      </div>
      <div className={styles.list}>
        {!short &&
          items.map((c) => {
            const kind = kindOf(c.kind);
            return (
              <article key={c.id} className={styles.item}>
                <span className={styles.thumb} style={{ display: "flex", alignItems: "center", justifyContent: "center", color: KIND[kind].color }}>
                  {c.photo_url ? (
                    // eslint-disable-next-line @next/next/no-img-element
                    <img src={c.photo_url} alt="" />
                  ) : (
                    <KindIcon kind={kind} size={24} width={2} />
                  )}
                </span>
                <div className={styles.main}>
                  <span className={styles.line}>
                    <Link href={cafeHref(c)}>{c.name}</Link>
                    <span className={styles.tag}>{kindLabel(t, kind)}</span>
                  </span>
                  <span className={styles.sub}>
                    {c.address && <span>{c.address}</span>}
                    {c.city_name && <span>{c.city_name}</span>}
                    <span>
                      ★ {rating(c.rating_avg)} · {c.checkins_count} calif.
                    </span>
                    <span>#{c.id}</span>
                  </span>
                </div>
                <div className={styles.actions}>
                  <button type="button" className={styles.btn} onClick={() => openEdit(c)}>
                    {t("admin.edit")}
                  </button>
                  <button type="button" className={`${styles.btn} ${styles.danger}`} onClick={() => remove(c)}>
                    {t("admin.deletePlace")}
                  </button>
                </div>
              </article>
            );
          })}
      </div>
      {short ? (
        <p className={styles.empty}>{t("admin.emptyPlaces")}</p>
      ) : items.length === 0 ? (
        <p className={styles.empty}>{loading ? t("common.loading") : t("admin.noPlaces")}</p>
      ) : null}
      <dialog ref={editRef} className={`sheet ${safety.dialog}`} aria-labelledby="admin-place-title" onClick={(e) => e.target === editRef.current && editRef.current?.close()}>
        <form
          className={safety.form}
          onSubmit={(e) => {
            e.preventDefault();
            save();
          }}
        >
          <h2 id="admin-place-title" className={safety.title}>
            {t("admin.editPlace")}
          </h2>
          <label className="field">
            {t("owner.name")}
            <input className="input" required maxLength={120} value={form.name} onChange={(e) => setForm({ ...form, name: e.target.value })} />
          </label>
          <label className="field">
            {t("owner.address")}
            <input className="input" maxLength={200} value={form.address} onChange={(e) => setForm({ ...form, address: e.target.value })} />
          </label>
          <fieldset className="seg">
            <legend className="field-legend">{t("admin.kind")}</legend>
            {KINDS.map((k) => (
              <label key={k}>
                <input type="radio" name="kind" checked={form.kind === k} onChange={() => setForm({ ...form, kind: k })} />
                <span>{kindLabel(t, k)}</span>
              </label>
            ))}
          </fieldset>
          <div className="field-grid">
            <label className="field">
              {t("admin.lat")}
              <input className="input" inputMode="decimal" value={form.lat} onChange={(e) => setForm({ ...form, lat: e.target.value })} />
            </label>
            <label className="field">
              {t("admin.lng")}
              <input className="input" inputMode="decimal" value={form.lng} onChange={(e) => setForm({ ...form, lng: e.target.value })} />
            </label>
          </div>
          {error && <p className="error">{error}</p>}
          <div className={safety.row2}>
            <button type="button" className="btn dark" onClick={() => editRef.current?.close()}>
              {t("common.cancel")}
            </button>
            <button className="btn" disabled={busy || !form.name.trim()}>
              {busy ? t("common.saving") : t("common.save")}
            </button>
          </div>
        </form>
      </dialog>
      {dialog}
    </>
  );
}
