import Link from "next/link";
import { redirect } from "next/navigation";
import { api, getToken, publicApi } from "@/lib/api";
import { PEOPLE } from "@/lib/copy";
import { loginHref } from "@/lib/links";
import type { Me, User } from "@/lib/types";
import { Back } from "@/components/Icons";
import PeopleList from "@/components/people/PeopleList";
import type { Person } from "@/components/people/PersonRow";
import styles from "@/components/people/People.module.css";

type List = "seguidores" | "siguiendo";

// Página de seguidores / siguiendo (en móvil; en escritorio el perfil abre lo mismo en un diálogo).
export default async function Seguidores({ username, list }: { username: string; list: List }) {
  const path = `/u/${username}/${list}`;
  if (!(await getToken())) redirect(loginHref(path));
  const name = encodeURIComponent(username);
  const [me, user, first] = await Promise.all([
    publicApi<Me>("/v1/me"),
    api<User>(`/v1/users/${name}`),
    api<{ items: Person[]; next_before: number | null }>(`/v1/users/${name}/${list === "seguidores" ? "followers" : "following"}`),
  ]);
  const viewer = me ? { id: me.id, username: me.username } : null;
  const count = { seguidores: user.followers_count, siguiendo: user.following_count };
  const label = { seguidores: PEOPLE.followers, siguiendo: PEOPLE.following };

  return (
    <main className={`wrap ${styles.page}`}>
      <div className="page" style={{ gap: 14 }}>
        <div className={styles.pageHead}>
          <Link href={`/u/${username}`} className={styles.back} aria-label={PEOPLE.back}>
            <Back />
          </Link>
          <span className={styles.pageTitle}>
            <b>{user.display_name || `@${user.username}`}</b>
            <span>@{user.username}</span>
          </span>
        </div>
        <nav className={styles.tabs} aria-label={`${PEOPLE.followers} y ${PEOPLE.following}`} style={{ margin: 0 }}>
          {(["seguidores", "siguiendo"] as List[]).map((l) => (
            <Link key={l} href={`/u/${username}/${l}`} aria-current={l === list ? "page" : undefined} replace>
              <b>{count[l]}</b>
              {label[l]}
            </Link>
          ))}
        </nav>
      </div>
      <div className="list">
        <div className={styles.pageBody}>
          <PeopleList key={list} source={{ list, username: user.username ?? username }} viewer={viewer} mine={me?.id === user.id} initial={first} />
        </div>
      </div>
    </main>
  );
}
