"use client";

import { useRouter } from "next/navigation";
import { useRef, useState } from "react";
import { clientApi } from "@/lib/client";
import { ADMIN, OWNER, SAFETY } from "@/lib/copy";
import type { Cafe } from "@/lib/types";
import { Pencil } from "../Icons";
import { useAsk } from "../admin/useAsk";
import { toast } from "../safety/Toaster";
import styles from "../safety/Safety.module.css";

type Fields = { name: string; address: string; description: string; website: string; instagram: string; phone: string };
const fromCafe = (c: Cafe): Fields => ({
  name: c.name,
  address: c.address ?? "",
  description: c.description ?? "",
  website: c.website ?? "",
  instagram: c.instagram ?? "",
  phone: c.phone ?? "",
});

// "Editar lugar" (dueño o admin, cafe.can_edit) y, solo para admin, "Borrar lugar (admin)" con confirmación.
export default function EditPlace({ cafe, admin = false }: { cafe: Cafe; admin?: boolean }) {
  const router = useRouter();
  const dialog = useRef<HTMLDialogElement>(null);
  const [f, setF] = useState<Fields>(() => fromCafe(cafe));
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [ask, confirmDialog] = useAsk();
  const set = (k: keyof Fields) => (e: { target: { value: string } }) => setF((s) => ({ ...s, [k]: e.target.value }));

  async function save() {
    setBusy(true);
    setError(null);
    try {
      await clientApi<Cafe>(`/cafes/${cafe.id}`, {
        method: "PATCH",
        body: JSON.stringify({
          name: f.name.trim(),
          address: f.address.trim() || null,
          description: f.description.trim() || null,
          website: f.website.trim() || null,
          instagram: f.instagram.trim().replace(/^@/, "") || null,
          phone: f.phone.trim() || null,
        }),
      });
      dialog.current?.close();
      toast(OWNER.saved);
      router.refresh();
    } catch (e) {
      setError(e instanceof Error ? e.message : SAFETY.failed);
    } finally {
      setBusy(false);
    }
  }

  function remove() {
    ask({
      title: ADMIN.deletePlaceTitle(cafe.name),
      lead: ADMIN.deletePlaceLead,
      action: ADMIN.deletePlace,
      run: async () => {
        await clientApi(`/admin/cafes/${cafe.id}`, { method: "DELETE" });
        toast(ADMIN.placeDeleted(cafe.name));
        router.replace("/");
        router.refresh();
      },
    });
  }

  return (
    <div className="owner-tools">
      {cafe.can_edit && (
        <button
          type="button"
          className="pill"
          onClick={() => {
            setF(fromCafe(cafe));
            setError(null);
            dialog.current?.showModal();
          }}
        >
          <Pencil size={15} />
          <span style={{ marginLeft: 6 }}>{OWNER.edit}</span>
        </button>
      )}
      {admin && (
        <button type="button" className="pill danger-pill" onClick={remove}>
          {ADMIN.deletePlace}
        </button>
      )}
      <dialog ref={dialog} className={`sheet ${styles.dialog}`} aria-labelledby="edit-place-title" onClick={(e) => e.target === dialog.current && dialog.current?.close()}>
        <form
          className={styles.form}
          onSubmit={(e) => {
            e.preventDefault();
            save();
          }}
        >
          <h2 id="edit-place-title" className={styles.title}>
            {OWNER.editTitle}
          </h2>
          <label className="field">
            {OWNER.name}
            <input className="input" required maxLength={120} value={f.name} onChange={set("name")} />
          </label>
          <label className="field">
            {OWNER.address}
            <input className="input" maxLength={200} value={f.address} onChange={set("address")} />
          </label>
          <label className="field">
            {OWNER.description}
            <textarea className={styles.textarea} maxLength={300} value={f.description} onChange={set("description")} placeholder={OWNER.descriptionPlaceholder} />
          </label>
          <div className="field-grid">
            <label className="field">
              {OWNER.website}
              <input className="input" type="url" inputMode="url" placeholder="https://" maxLength={200} value={f.website} onChange={set("website")} />
            </label>
            <label className="field">
              {OWNER.instagram}
              <input className="input" autoCapitalize="none" placeholder="@tulugar" maxLength={60} value={f.instagram} onChange={set("instagram")} />
            </label>
          </div>
          <label className="field">
            {OWNER.phoneLabel}
            <input className="input" type="tel" inputMode="tel" maxLength={30} value={f.phone} onChange={set("phone")} />
          </label>
          {error && <p className="error">{error}</p>}
          <div className={styles.row2}>
            <button type="button" className="btn dark" onClick={() => dialog.current?.close()}>
              {SAFETY.cancel}
            </button>
            <button className="btn" disabled={busy || !f.name.trim()}>
              {busy ? OWNER.saving : OWNER.save}
            </button>
          </div>
        </form>
      </dialog>
      {confirmDialog}
    </div>
  );
}
