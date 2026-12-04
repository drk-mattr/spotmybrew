"use client";

import SparkMD5 from "spark-md5";
import { LOC_COOKIE, parseLoc, roundLoc, type Loc } from "@/lib/loc";
import type { T } from "@/i18n/translate";

// Llamadas desde el navegador. Pasan por /api/v1 (route handler) que agrega el token de la cookie httpOnly.
export async function clientApi<T>(path: string, init: RequestInit = {}): Promise<T> {
  const res = await fetch(`/api/v1${path}`, {
    ...init,
    headers: { Accept: "application/json", "Content-Type": "application/json", ...init.headers },
  });
  if (res.status === 401 && typeof window !== "undefined" && !path.startsWith("/auth")) {
    window.location.href = "/entrar";
  }
  const body = res.status === 204 ? undefined : await res.json().catch(() => ({}));
  if (!res.ok) throw new Error(body?.error ?? `Error ${res.status}`);
  return body as T;
}

async function md5Base64(file: Blob) {
  const buffer = await file.arrayBuffer();
  const hex = SparkMD5.ArrayBuffer.hash(buffer);
  const bytes = hex.match(/.{2}/g)!.map((h) => parseInt(h, 16));
  return btoa(String.fromCharCode(...bytes));
}

export const PHOTO_MAX_PX = 2000;

// Reduce la foto a máximo PHOTO_MAX_PX por lado y la pasa a JPEG antes de subirla.
// Si el navegador no puede decodificarla (p. ej. HEIC en Chrome), se sube tal cual y el servidor la procesa.
export async function preparePhoto(file: File): Promise<File> {
  try {
    const bitmap = await createImageBitmap(file, { imageOrientation: "from-image" });
    const scale = Math.min(1, PHOTO_MAX_PX / Math.max(bitmap.width, bitmap.height));
    if (scale === 1 && file.type === "image/jpeg" && file.size < 4_000_000) {
      bitmap.close();
      return file;
    }
    const canvas = document.createElement("canvas");
    canvas.width = Math.round(bitmap.width * scale);
    canvas.height = Math.round(bitmap.height * scale);
    canvas.getContext("2d")!.drawImage(bitmap, 0, 0, canvas.width, canvas.height);
    bitmap.close();
    const blob = await new Promise<Blob | null>((r) => canvas.toBlob(r, "image/jpeg", 0.86));
    if (!blob) return file;
    const name = (file.name || "foto").replace(/\.[^.]+$/, "") + ".jpg";
    return new File([blob], name, { type: "image/jpeg" });
  } catch {
    return file;
  }
}

export const AVATAR_PX = 800;

// Foto de perfil: recorte cuadrado al centro (máximo AVATAR_PX) en JPEG. Si no se puede decodificar
// (HEIC en Chrome), se sube tal cual y el servidor la recorta.
export async function prepareAvatar(file: File): Promise<File> {
  try {
    const bitmap = await createImageBitmap(file, { imageOrientation: "from-image" });
    const side = Math.min(bitmap.width, bitmap.height);
    const out = Math.min(AVATAR_PX, side);
    const canvas = document.createElement("canvas");
    canvas.width = out;
    canvas.height = out;
    canvas.getContext("2d")!.drawImage(bitmap, (bitmap.width - side) / 2, (bitmap.height - side) / 2, side, side, 0, 0, out, out);
    bitmap.close();
    const blob = await new Promise<Blob | null>((r) => canvas.toBlob(r, "image/jpeg", 0.88));
    if (!blob) return file;
    return new File([blob], "avatar.jpg", { type: "image/jpeg" });
  } catch {
    return file;
  }
}

// PUT a R2 con XHR para tener progreso. Solo manda los headers que regresó el API (Content-Type, Content-MD5, …).
function put(url: string, headers: Record<string, string>, body: Blob, onProgress?: (fraction: number) => void, t?: T) {
  return new Promise<void>((resolve, reject) => {
    const xhr = new XMLHttpRequest();
    xhr.open("PUT", url);
    Object.entries(headers).forEach(([k, v]) => xhr.setRequestHeader(k, v));
    xhr.upload.onprogress = (e) => e.lengthComputable && onProgress?.(e.loaded / e.total);
    xhr.onload = () => (xhr.status >= 200 && xhr.status < 300 ? resolve() : reject(new Error(t ? t("upload.failed") : "No se pudo subir la foto. Intenta de nuevo.")));
    xhr.onerror = () => reject(new Error(t ? t("upload.offline") : "No se pudo subir la foto. Revisa tu conexión e intenta de nuevo."));
    xhr.send(body);
  });
}

// Sube una foto directo a R2 y regresa el signed_id para mandarlo en el check-in (o como avatar).
export async function uploadPhoto(
  original: File,
  onProgress?: (fraction: number) => void,
  prepare: (file: File) => Promise<File> = preparePhoto,
  // Para los mensajes de error en el idioma del usuario (sin t: español).
  t?: T,
): Promise<string> {
  const file = await prepare(original);
  const checksum = await md5Base64(file);
  const { signed_id, direct_upload } = await clientApi<{
    signed_id: string;
    direct_upload: { url: string; headers: Record<string, string> };
  }>("/uploads", {
    method: "POST",
    body: JSON.stringify({
      blob: { filename: file.name || "foto.jpg", byte_size: file.size, checksum, content_type: file.type || "image/jpeg" },
    }),
  });

  await put(direct_upload.url, direct_upload.headers, file, onProgress, t);
  return signed_id;
}

// `t`: mensajes de error en el idioma del usuario (sin t: español).
export function getPosition(t?: T): Promise<{ lat: number; lng: number }> {
  return new Promise((resolve, reject) => {
    if (!navigator.geolocation) return reject(new Error(t ? t("location.unsupported") : "Tu navegador no comparte ubicación"));
    navigator.geolocation.getCurrentPosition(
      (p) => {
        const pos = { lat: p.coords.latitude, lng: p.coords.longitude };
        saveLoc(pos);
        resolve(pos);
      },
      () => reject(new Error(t ? t("location.denied") : "Activa la ubicación para ver lugares cerca")),
      { enableHighAccuracy: true, timeout: 10000, maximumAge: 60000 },
    );
  });
}

// Tu ubicación solo si ya diste permiso antes (nunca muestra el aviso del navegador).
export async function knownPosition(): Promise<{ lat: number; lng: number } | null> {
  try {
    if (!navigator.permissions || !navigator.geolocation) return null;
    const status = await navigator.permissions.query({ name: "geolocation" });
    if (status.state !== "granted") return null;
    return await getPosition();
  } catch {
    return null;
  }
}

export function readLoc(): Loc | null {
  if (typeof document === "undefined") return null;
  return parseLoc(document.cookie.split("; ").find((c) => c.startsWith(`${LOC_COOKIE}=`))?.slice(LOC_COOKIE.length + 1));
}

// Guarda la ubicación redondeada para que el servidor pinte "cerca de ti".
export function saveLoc(p: Loc) {
  const r = roundLoc(p);
  document.cookie = `${LOC_COOKIE}=${r.lat},${r.lng}; path=/; max-age=${60 * 60 * 24 * 30}; samesite=lax`;
}

// Si la ubicación nueva está a más de ~1.5 km de la que tenía guardada (o no había).
export const movedFrom = (prev: Loc | null, p: Loc) => !prev || Math.abs(prev.lat - p.lat) > 0.015 || Math.abs(prev.lng - p.lng) > 0.015;
