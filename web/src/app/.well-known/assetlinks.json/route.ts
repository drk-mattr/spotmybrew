// Android App Links: con la app instalada, Android abre en ella los links de spotmybrew.com que declara
// android/app/src/main/AndroidManifest.xml (/i, /u, /cafeterias) en vez del navegador. Android verifica el dominio
// con este archivo: package + huella SHA-256 del certificado con el que se firma la app que llega al teléfono.
// Con Play App Signing es la huella de "Certificado de la clave de firma de apps" (Play Console → Integridad de la
// app → Firma de apps), no la de tu keystore de subida. Si instalas builds firmados de otra forma (debug, APK
// directo), agrega también esa huella.
const PACKAGE = "com.spotmybrew.app";
const SHA256_CERT_FINGERPRINTS: string[] = [
  // "AA:BB:CC:…" (32 bytes en hex separados por ":")
];

export const dynamic = "force-static";

export function GET() {
  return Response.json(
    [
      {
        relation: ["delegate_permission/common.handle_all_urls"],
        target: { namespace: "android_app", package_name: PACKAGE, sha256_cert_fingerprints: SHA256_CERT_FINGERPRINTS },
      },
    ],
    { headers: { "Cache-Control": "public, max-age=3600" } },
  );
}
