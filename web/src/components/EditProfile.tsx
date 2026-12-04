"use client";

import { useRouter } from "next/navigation";
import { useRef, useState } from "react";
import { clientApi, prepareAvatar, uploadPhoto } from "@/lib/client";
import { useT } from "@/i18n/client";
import type { Me, User } from "@/lib/types";
import Avatar from "./Avatar";
import { toast } from "./safety/Toaster";
import DeleteAccount from "./safety/DeleteAccount";
import LegalLinks from "./safety/LegalLinks";

const MAX_BYTES = 10 * 1024 * 1024;
const TYPES = ["image/jpeg", "image/png", "image/webp", "image/heic", "image/heif"];

// Píldora "Editar": hoja con foto de perfil (cambiar / quitar), cambio de @usuario, "Cerrar sesión", eliminar cuenta y links legales.
export default function EditProfile({ user }: { user: Pick<User, "id" | "username" | "display_name" | "avatar_url"> }) {
  const username = user.username ?? "";
  const router = useRouter();
  const t = useT();
  const dialog = useRef<HTMLDialogElement>(null);
  const fileInput = useRef<HTMLInputElement>(null);
  const [value, setValue] = useState(username);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  // undefined = la que viene del servidor; null = sin foto.
  const [avatar, setAvatar] = useState<string | null | undefined>(undefined);
  const [photoBusy, setPhotoBusy] = useState<string | null>(null);
  const [photoError, setPhotoError] = useState<string | null>(null);
  const shown = avatar === undefined ? user.avatar_url : (avatar ?? undefined);

  async function pickPhoto(file: File | undefined) {
    if (!file) return;
    setPhotoError(null);
    const isHeic = /\.(heic|heif)$/i.test(file.name);
    if (file.type ? !TYPES.includes(file.type) && !isHeic : !isHeic) return setPhotoError(t("avatar.badType"));
    if (file.size > MAX_BYTES) return setPhotoError(t("avatar.tooBig"));
    setPhotoBusy(t("avatar.uploading", { pct: 0 }));
    try {
      const signedId = await uploadPhoto(file, (f) => setPhotoBusy(t("avatar.uploading", { pct: Math.round(f * 100) })), prepareAvatar, t);
      setPhotoBusy(t("common.saving"));
      const me = await clientApi<Me>("/me", { method: "PATCH", body: JSON.stringify({ avatar: signedId }) });
      setAvatar(me.avatar_url ?? URL.createObjectURL(file));
      toast(t("avatar.updated"));
      router.refresh();
    } catch (e) {
      const msg = e instanceof Error ? e.message : "";
      setPhotoError(/uploads_unavailable|503/.test(msg) ? t("avatar.unavailable") : msg || t("avatar.unavailable"));
    } finally {
      setPhotoBusy(null);
      if (fileInput.current) fileInput.current.value = "";
    }
  }

  async function removePhoto() {
    setPhotoError(null);
    setPhotoBusy(t("common.saving"));
    try {
      await clientApi<Me>("/me", { method: "PATCH", body: JSON.stringify({ avatar: null }) });
      setAvatar(null);
      toast(t("avatar.removed"));
      router.refresh();
    } catch (e) {
      setPhotoError(e instanceof Error ? e.message : t("avatar.unavailable"));
    } finally {
      setPhotoBusy(null);
    }
  }

  async function save() {
    setBusy(true);
    setError(null);
    try {
      const me = await clientApi<Me>("/me", { method: "PATCH", body: JSON.stringify({ username: value }) });
      dialog.current?.close();
      router.replace(`/u/${me.username}`);
      router.refresh();
    } catch (e) {
      setError(e instanceof Error ? e.message : t("common.tryAgain"));
    } finally {
      setBusy(false);
    }
  }

  async function logout() {
    await fetch("/api/session", { method: "DELETE" });
    router.replace("/entrar");
    router.refresh();
  }

  return (
    <>
      <button type="button" className="pill" onClick={() => dialog.current?.showModal()}>
        {t("editProfile.open")}
      </button>
      <dialog ref={dialog} className="sheet" aria-labelledby="edit-title" onClick={(e) => e.target === dialog.current && dialog.current?.close()}>
        <form
          method="dialog"
          onSubmit={(e) => {
            e.preventDefault();
            save();
          }}
          style={{ display: "flex", flexDirection: "column", gap: 16 }}
        >
          <h2 id="edit-title" className="h1" style={{ fontSize: 28, letterSpacing: "-0.03em" }}>
            {t("editProfile.title")}
          </h2>
          <div className="field">
            {t("avatar.label")}
            <div className="avatar-edit">
              <Avatar user={{ ...user, avatar_url: shown }} size={72} accent />
              <div className="avatar-edit-actions">
                <div style={{ display: "flex", gap: 8, flexWrap: "wrap" }}>
                  <button type="button" className="pill on" disabled={Boolean(photoBusy)} onClick={() => fileInput.current?.click()}>
                    {shown ? t("avatar.change") : t("avatar.add")}
                  </button>
                  {shown && (
                    <button type="button" className="pill" disabled={Boolean(photoBusy)} onClick={removePhoto}>
                      {t("avatar.remove")}
                    </button>
                  )}
                </div>
                <span className="avatar-edit-hint" role="status" aria-live="polite">
                  {photoBusy ?? t("avatar.hint")}
                </span>
              </div>
              <input
                ref={fileInput}
                type="file"
                accept="image/jpeg,image/png,image/webp,image/heic,image/heif,.heic,.heif"
                hidden
                onChange={(e) => pickPhoto(e.target.files?.[0])}
              />
            </div>
            {photoError && <p className="error">{photoError}</p>}
          </div>
          <label className="field">
            {t("editProfile.username")}
            <input
              className="input"
              autoCapitalize="none"
              autoCorrect="off"
              value={value}
              onChange={(e) => setValue(e.target.value.toLowerCase().replace(/[^a-z0-9_]/g, "").slice(0, 20))}
            />
          </label>
          <span className="muted" style={{ fontSize: 13 }}>
            {t("auth.usernameHint")}
          </span>
          {error && <p className="error">{error}</p>}
          <button className="btn" disabled={busy || value.length < 3 || value === username}>
            {busy ? t("common.saving") : t("common.save")}
          </button>
          <button type="button" className="btn dark" onClick={logout}>
            {t("editProfile.logout")}
          </button>
        </form>
        <div style={{ display: "flex", flexDirection: "column", gap: 16, marginTop: 16 }}>
          <DeleteAccount />
          <LegalLinks />
        </div>
      </dialog>
    </>
  );
}
