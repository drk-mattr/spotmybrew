import type { Metadata } from "next";
import { api, getToken, publicApi } from "@/lib/api";
import type { Checkin, Me, Page, User } from "@/lib/types";
import Perfil from "@/screens/Perfil";

export async function generateMetadata({ params }: { params: Promise<{ username: string }> }): Promise<Metadata> {
  const { username } = await params;
  const user = await publicApi<User>(`/v1/users/${encodeURIComponent(username)}`);
  if (!user) return {};
  const title = user.display_name ? `${user.display_name} (@${user.username})` : `@${user.username}`;
  const description = `${user.cafes_count} lugares descubiertos y ${user.checkins_count} check-ins en SpotMyBrew.`;
  return { title, description, openGraph: { title, description, ...(user.avatar_url ? { images: [user.avatar_url] } : {}) } };
}

export default async function UserPage({ params }: { params: Promise<{ username: string }> }) {
  const { username } = await params;
  const name = encodeURIComponent(username);
  const token = await getToken();
  const [me, user, history] = await Promise.all([
    token ? publicApi<Me>("/v1/me") : null,
    api<User>(`/v1/users/${name}`),
    api<Page<Checkin>>(`/v1/users/${name}/checkins`),
  ]);

  return <Perfil user={user} history={history} isMe={me?.id === user.id} loggedIn={Boolean(me)} viewerId={me?.id} />;
}
