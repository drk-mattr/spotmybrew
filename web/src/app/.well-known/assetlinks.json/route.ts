// Android App Links: con la app instalada, Android abre en ella los links de spotmybrew.com que declara
// android/app/src/main/AndroidManifest.xml (/i, /u, /cafeterias) en vez del navegador. Android verifica el dominio
// con este archivo: package + huella SHA-256 del certificado con el que se firma la app que llega al teléfono.
// Con Play App Signing es la huella de "Certificado de la clave de firma de apps" (Play Console → Integridad de la
// app → Firma de apps), no la de tu keystore de subida. Si instalas builds firmados de otra forma (debug, APK
// directo), agrega también esa huella.
const PACKAGE = "com.spotmybrew.app";
const SHA256_CERT_FINGERPRINTS: string[] = [
  // Clave de firma de Google Play (Play Console, 26 dic 2026).
  "8B:BB:86:AE:74:82:09:CB:F7:C0:83:57:9C:08:B9:5E:08:06:16:10:87:9F:F0:DF:AF:74:C2:B5:0E:60:12:E8",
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
