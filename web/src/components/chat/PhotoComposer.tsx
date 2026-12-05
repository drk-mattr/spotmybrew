"use client";

import { useEffect, useState } from "react";
import { useT } from "@/i18n/client";
import { uploadPhoto } from "@/lib/client";
import PhotoEditor, { useEditablePhoto } from "../photo/PhotoEditor";
import Sheet from "./Sheet";
import s from "./Chat.module.css";

// Mandar una foto al chat: mismo editor de filtros que al calificar. `onSend` recibe el signed_id.
export default function PhotoComposer({ file, onClose, onSend }: { file: File; onClose: () => void; onSend: (signedId: string) => Promise<void> }) {
  const t = useT();
  const photo = useEditablePhoto();
  const { set } = photo;
  const [progress, setProgress] = useState<number | null>(null);
  const [error, setError] = useState<string | null>(null);
  const busy = progress != null;

  useEffect(() => {
    set(file);
  }, [file, set]);

  async function send() {
    setError(null);
    setProgress(0);
    try {
      const out = await photo.result();
      if (!out) return;
      const signedId = await uploadPhoto(out.file, setProgress, out.ready ? async (f) => f : undefined, t);
      await onSend(signedId);
      onClose();
    } catch (e) {
      setError(e instanceof Error ? e.message : t("photos.uploadFailed"));
      setProgress(null);
    }
  }

  return (
    <Sheet title={t("chat.sendPhoto")} onClose={() => !busy && onClose()} className={s.wideSheet}>
      <div className={s.sheetBody}>
        <PhotoEditor source={photo.source} loading={photo.loading} edit={photo.edit} onChange={photo.setEdit} disabled={busy} maxHeight={380}>
          {progress != null && (
            <div className="upload-bar" role="progressbar" aria-valuenow={Math.round(progress * 100)} aria-valuemin={0} aria-valuemax={100}>
              <span style={{ width: `${Math.max(4, progress * 100)}%` }} />
            </div>
          )}
        </PhotoEditor>
        {error && <p className="error">{error}</p>}
        <button type="button" className="btn" disabled={busy || photo.loading} onClick={send}>
          {busy ? t("photos.uploading", { pct: Math.round(progress! * 100) }) : t("chat.send")}
        </button>
      </div>
    </Sheet>
  );
}
