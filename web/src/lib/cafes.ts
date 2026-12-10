import { kindOf } from "@/lib/kinds";
import type { Cafe, MapCafe } from "@/lib/types";

// Un lugar completo (top, búsquedas) en la forma ligera del mapa.
export const toMapCafe = (c: Cafe | MapCafe): MapCafe => ({
  id: c.id,
  slug: c.slug,
  kind: kindOf(c.kind),
  name: c.name,
  address: c.address,
  lat: c.lat,
  lng: c.lng,
  rating_avg: c.rating_avg,
  checkins_count: c.checkins_count,
  rank: c.rank ?? null,
  photo_url: c.photo_url ?? null,
  favorited: c.favorited,
  city_name: c.city_name,
});
