// Universal links de iOS: la app (team N7C26WC5U7, bundle com.spotmybrew.app de ios/project.yml) abre los links
// que se comparten: invitación (/i/x), perfil (/u/x) y lugar (/cafeterias/<slug>, con ?checkin=<public_id> para
// una calificación) y links cortos (/s/<code>, la app le pide el destino al API). Sin la app instalada, iOS abre esta web. Apple lo pide como JSON, sin redirect y sin extensión.
const APP_ID = "N7C26WC5U7.com.spotmybrew.app";
const PATHS = ["/i/*", "/u/*", "/cafeterias/*", "/s/*"];

export const dynamic = "force-static";

export function GET() {
  return Response.json(
    {
      applinks: {
        // appIDs/components: iOS 13+; appID/paths: formato anterior (lo ignoran las versiones nuevas).
        apps: [],
        details: [{ appIDs: [APP_ID], components: PATHS.map((p) => ({ "/": p })), appID: APP_ID, paths: PATHS }],
      },
    },
    { headers: { "Cache-Control": "public, max-age=3600" } },
  );
}
