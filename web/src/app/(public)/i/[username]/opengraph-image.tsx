import { ImageResponse } from "next/og";
import { publicApi } from "@/lib/api";
import type { User } from "@/lib/types";
import { getT } from "@/i18n/server";
import { initial } from "@/lib/format";

export const alt = "SpotMyBrew";
export const size = { width: 1200, height: 630 };
export const contentType = "image/png";

// La foto de perfil como data URL (solo PNG/JPEG, que es lo que el render sabe pintar). Si falla, la inicial.
async function avatarData(url: string | undefined) {
  if (!url) return null;
  try {
    const res = await fetch(url);
    const type = res.headers.get("content-type") ?? "";
    if (!res.ok || !/image\/(png|jpe?g)/.test(type)) return null;
    const bytes = new Uint8Array(await res.arrayBuffer());
    let bin = "";
    for (let i = 0; i < bytes.length; i += 0x8000) bin += String.fromCharCode(...bytes.subarray(i, i + 0x8000));
    return `data:${type};base64,${btoa(bin)}`;
  } catch {
    return null;
  }
}

// Imagen para compartir el link de invitación: "@x te invita a SpotMyBrew" con su foto.
export default async function Image({ params }: { params: Promise<{ username: string }> }) {
  const { username } = await params;
  const user = await publicApi<User>(`/v1/users/${encodeURIComponent(username)}`);
  const t = await getT();
  const handle = user?.username ?? username;
  const photo = await avatarData(user?.avatar_url);
  const name = user?.display_name || handle;

  return new ImageResponse(
    (
      <div style={{ width: "100%", height: "100%", display: "flex", alignItems: "center", gap: 64, padding: "0 90px", background: "#120e0b", color: "#f6ebdd" }}>
        <div style={{ width: 300, height: 300, borderRadius: 150, background: "#ff6a2b", border: "8px solid #ff6a2b", display: "flex", alignItems: "center", justifyContent: "center", overflow: "hidden", flex: "none", fontSize: 140, fontWeight: 800, color: "#120e0b" }}>
          {photo ? (
            <img src={photo} alt="" width={284} height={284} style={{ width: 284, height: 284, borderRadius: 142, objectFit: "cover" }} />
          ) : (
            initial({ username: handle, display_name: user?.display_name ?? null })
          )}
        </div>
        <div style={{ display: "flex", flexDirection: "column", gap: 18, flex: 1, minWidth: 0 }}>
          <div style={{ fontSize: 30, fontWeight: 700, color: "#ff6a2b", letterSpacing: 2 }}>SPOTMYBREW</div>
          <div style={{ fontSize: 64, fontWeight: 800, lineHeight: 1.05, letterSpacing: -1.5 }}>{t("invite.title", { user: handle })}</div>
          {name !== handle && <div style={{ fontSize: 32, color: "#b5a595" }}>{name}</div>}
          <div style={{ fontSize: 28, color: "#e4d6c6", lineHeight: 1.35 }}>{t("invite.ogLead")}</div>
        </div>
      </div>
    ),
    size,
  );
}
