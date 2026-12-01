"use client";

import SparkMD5 from "spark-md5";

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

async function md5Base64(file: File) {
  const buffer = await file.arrayBuffer();
  const hex = SparkMD5.ArrayBuffer.hash(buffer);
  const bytes = hex.match(/.{2}/g)!.map((h) => parseInt(h, 16));
  return btoa(String.fromCharCode(...bytes));
}

// Sube una foto directo a R2 y regresa el signed_id para mandarlo en el check-in.
export async function uploadPhoto(file: File): Promise<string> {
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

  const put = await fetch(direct_upload.url, { method: "PUT", headers: direct_upload.headers, body: file });
  if (!put.ok) throw new Error("No se pudo subir la foto");
  return signed_id;
}

export function getPosition(): Promise<{ lat: number; lng: number }> {
  return new Promise((resolve, reject) => {
    if (!navigator.geolocation) return reject(new Error("Tu navegador no comparte ubicación"));
    navigator.geolocation.getCurrentPosition(
      (p) => resolve({ lat: p.coords.latitude, lng: p.coords.longitude }),
      () => reject(new Error("Activa la ubicación para ver cafeterías cerca")),
      { enableHighAccuracy: true, timeout: 10000, maximumAge: 60000 },
    );
  });
}
