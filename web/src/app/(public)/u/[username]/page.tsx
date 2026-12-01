import { api, getToken, publicApi } from "@/lib/api";
import type { Checkin, Me, Page, User } from "@/lib/types";
import Perfil from "@/screens/Perfil";

export default async function UserPage({ params }: { params: Promise<{ username: string }> }) {
  const { username } = await params;
  const name = encodeURIComponent(username);
  const token = await getToken();
  const [me, user, history] = await Promise.all([
    token ? publicApi<Me>("/v1/me") : null,
    api<User>(`/v1/users/${name}`),
    api<Page<Checkin>>(`/v1/users/${name}/checkins`),
  ]);

  return <Perfil user={user} history={history} isMe={me?.id === user.id} loggedIn={Boolean(me)} />;
}
