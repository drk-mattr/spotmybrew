import type { Metadata } from "next";
import { notFound } from "next/navigation";
import { api, ApiError, getToken, publicApi } from "@/lib/api";
import type { Cafe, DrinkResult, FeedPage, Me, User } from "@/lib/types";

type FavPage<T> = { items: T[]; next_before: number | null };
import Perfil from "@/screens/Perfil";
import { PROFILE_TABS, type ProfileTab } from "@/components/profile/tabs";
import { getT } from "@/i18n/server";

export async function generateMetadata({ params }: { params: Promise<{ username: string }> }): Promise<Metadata> {
  const { username } = await params;
  const user = await publicApi<User>(`/v1/users/${encodeURIComponent(username)}`);
  if (!user) return {};
  const title = user.display_name ? `${user.display_name} (@${user.username})` : `@${user.username}`;
  const t = await getT();
  const description = t("profile.metaDescription", { places: user.cafes_count, checkins: user.checkins_count });
  return { title, description, openGraph: { title, description, ...(user.avatar_url ? { images: [user.avatar_url] } : {}) } };
}

export default async function UserPage({ params, searchParams }: { params: Promise<{ username: string }>; searchParams: Promise<{ tab?: string }> }) {
  const { username } = await params;
  const { tab } = await searchParams;
  const name = encodeURIComponent(username);
  const token = await getToken();
  // Usuario que no existe (o baneado): 404 en vez de error.
  const [me, user, history] = await Promise.all([
    token ? publicApi<Me>("/v1/me") : null,
    api<User>(`/v1/users/${name}`),
    // Sus check-ins y reposts mezclados por fecha; las siguientes páginas las pide ProfileTabs con `next_cursor`.
    // Cuenta privada que no sigues (v10): 403 private_account → null y el perfil sale con el candado.
    api<FeedPage>(`/v1/users/${name}/checkins`).catch((e) => {
      if (e instanceof ApiError && e.status === 403) return null;
      throw e;
    }),
  ]).catch((e) => {
    if (e instanceof ApiError && e.status === 404) notFound();
    throw e;
  });

  const isMe = me?.id === user.id;
  const locked = !isMe && (Boolean(user.locked) || history === null);
  // Favoritos: privados, solo en mi perfil. Si el API todavía no los tiene, la sección no sale.
  const [favCafes, favDrinks] = isMe
    ? await Promise.all([publicApi<FavPage<Cafe>>("/v1/me/favorites?type=cafe"), publicApi<FavPage<DrinkResult>>("/v1/me/favorites?type=drink")])
    : [null, null];
  const favorites = favCafes && favDrinks ? { cafes: favCafes, drinks: favDrinks } : null;

  return (
    <Perfil
      user={user}
      history={history ?? { items: [] }}
      locked={locked}
      isMe={isMe}
      loggedIn={Boolean(me)}
      viewerId={me?.id}
      viewerUsername={me?.username}
      favorites={favorites}
      admin={Boolean(me?.admin)}
      inviteUrl={isMe ? me?.invite_url : null}
      tab={PROFILE_TABS.includes(tab as ProfileTab) ? (tab as ProfileTab) : undefined}
    />
  );
}
