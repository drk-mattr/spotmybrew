// Solo desarrollo: renderiza cada pantalla con datos de ejemplo para compararla con los mockups.
// Este archivo no existe en producción (ver pageExtensions en next.config.ts).
import { notFound } from "next/navigation";
import type { Cafe, Checkin, Me, Place } from "@/lib/types";
import TabBar from "@/components/TabBar";
import Inicio from "@/screens/Inicio";
import Donde from "@/screens/Donde";
import Estrellas from "@/screens/Estrellas";
import Listo from "@/screens/Listo";
import Cafeteria from "@/screens/Cafeteria";
import { Tabs, TopList } from "@/screens/Explorar";
import Perfil from "@/screens/Perfil";
import Entrar from "@/screens/Entrar";

const ago = (min: number) => new Date(Date.now() - min * 60_000).toISOString();
const me: Me = { id: 1, username: "rafa", display_name: "Rafael", email: "rafa@correo.com", needs_username: false, checkins_count: 12, cafes_count: 9, following_count: 24, followers_count: 31 };
const ana = { id: 2, username: "ana", display_name: "Ana" };
const luis = { id: 4, username: "luis", display_name: "Luis" };
const misa = { id: 3, username: "misa", display_name: "Misa" };
const PHOTO = "data:image/svg+xml;utf8," + encodeURIComponent('<svg xmlns="http://www.w3.org/2000/svg" width="10" height="10"><rect width="10" height="10" fill="#2B1C12"/></svg>');

const cafe = (id: number, name: string, avg: number, n: number, d: number, rank: number | null): Cafe => ({
  id, kind: "coffee", place_id: null, name, address: "Av. Revolución 1234", lat: 32.53, lng: -117.03, city: "tijuana", rating_avg: avg, checkins_count: n, score: avg, distance_m: d, rank, photo_url: null,
});
const top = [cafe(2, "Café La Mesa", 4.8, 21, 220, 1), cafe(1, "Tostador Norte", 4.6, 39, 40, 2), cafe(3, "Barra 664", 4.3, 9, 350, 3), cafe(4, "Grano Fino", 4.1, 6, 600, 4)];
const ck = (id: number, user: Checkin["user"], c: Cafe, r: number, drink: string | null, note: string | null, min: number, photo?: string): Checkin => ({
  id, rating: r, drink, note, created_at: ago(min), user, cafe: { id: c.id, name: c.name, rating_avg: c.rating_avg }, ...(photo ? { photo_url: photo } : {}),
});
const feed = [
  ck(1, ana, top[1], 4.5, "Latte", "El arte latte bien bonito y la leche en su punto.", 12, PHOTO),
  ck(2, luis, top[0], 5, "Cold brew", null, 40),
  ck(3, misa, top[2], 4, "Americano", "Buen café, se llena a la hora de la comida.", 90),
];
const place = (c: Cafe): Place => ({ id: c.id, kind: c.kind, place_id: null, name: c.name, address: c.address, lat: c.lat, lng: c.lng, rating_avg: c.rating_avg, checkins_count: c.checkins_count, distance_m: c.distance_m });
const places = [place(top[1]), place(top[0]), place(top[2]), { ...place(top[3]), id: null, place_id: "x", rating_avg: null, checkins_count: 0 }];

export default async function DevScreen({ params, searchParams }: { params: Promise<{ screen: string }>; searchParams: Promise<{ tab?: string }> }) {
  const { screen } = await params;
  const { tab: tabParam } = await searchParams;
  switch (screen) {
    case "entrar":
      return <Entrar />;
    case "entrar-codigo":
      return <Entrar initial={{ step: "code", email: "rafa@correo.com", code: "481" }} />;
    case "inicio":
      return (
        <>
          <Inicio me={me} feed={{ items: feed, next_cursor: null }} />
          <TabBar active="inicio" />
        </>
      );
    case "calificar":
      return <Donde fixture={{ pos: { lat: 32.53, lng: -117.03 }, places }} />;
    case "estrellas":
      return <Estrellas target={{ name: "Tostador Norte", cafe_id: "1" }} initial={{ value: 4, drink: "Latte" }} />;
    case "estrellas-vacio":
      return <Estrellas target={{ name: "Tostador Norte", cafe_id: "1" }} />;
    case "listo":
      return <Listo cafe={{ ...top[1], checkins_count: 39 }} count={12} mine={4} />;
    case "cafeteria":
      return (
        <>
          <Cafeteria cafe={top[1]} checkins={{ items: [ck(5, ana, top[1], 4.5, "Latte", "El arte latte bien bonito y la leche en su punto.", 12), ck(6, misa, top[1], 4, "Americano", "Buen café, se llena a la hora de la comida.", 300)], next_before: null }} />
          <TabBar active="explorar" />
        </>
      );
    case "explorar":
      return (
        <>
          <main>
            <Tabs tab="top" />
            <div className="list">
              <TopList items={top} />
            </div>
          </main>
          <TabBar active="explorar" />
        </>
      );
    case "perfil":
    case "perfil-vacio":
      return (
        <>
          <Perfil
            user={screen === "perfil" ? me : { ...me, checkins_count: 0, cafes_count: 0, following_count: 0 }}
            isMe
            viewerId={me.id}
            viewerUsername={me.username}
            inviteUrl="https://spotmybrew.com/i/rafa"
            favorites={{ cafes: { items: screen === "perfil" ? [top[0], top[2]] : [], next_before: null }, drinks: { items: [], next_before: null } }}
            history={{
              items:
                screen === "perfil"
                  ? [
                      ck(7, me, top[1], 4, "Latte", "Muy buen balance, nada amargo.", 30, PHOTO),
                      { ...ck(1, ana, top[1], 4.5, "Latte", "El arte latte bien bonito y la leche en su punto.", 12, PHOTO), reposted_by: { id: me.id, username: me.username, display_name: me.display_name }, feed_id: "r1" },
                      ck(8, me, top[0], 5, "Cold brew", null, 60 * 24),
                      ck(9, me, top[2], 4.5, "Americano", null, 60 * 24 * 3, PHOTO),
                      ck(10, me, top[3], 4, "Flat white", null, 60 * 24 * 4, PHOTO),
                    ]
                  : [],
              next_cursor: null,
            }}
            tab={(["posts", "fotos", "favoritos"] as const).find((k) => k === tabParam)}
          />
          <TabBar active="perfil" />
        </>
      );
    default:
      notFound();
  }
}
