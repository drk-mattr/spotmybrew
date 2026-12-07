// Universal links de iOS (contrato v8): la app (team N7C26WC5U7, bundle com.spotmybrew.app de ios/project.yml)
// abre los links de invitación (/i/x) y de perfil (/u/x). Apple lo pide como JSON, sin redirect y sin extensión.
const APP_ID = "N7C26WC5U7.com.spotmybrew.app";

export const dynamic = "force-static";

export function GET() {
  return Response.json(
    {
      applinks: {
        // appIDs/components: iOS 13+; appID/paths: formato anterior (lo ignoran las versiones nuevas).
        apps: [],
        details: [{ appIDs: [APP_ID], components: [{ "/": "/i/*" }, { "/": "/u/*" }], appID: APP_ID, paths: ["/i/*", "/u/*"] }],
      },
    },
    { headers: { "Cache-Control": "public, max-age=3600" } },
  );
}
