import Link from "next/link";
import { redirect } from "next/navigation";
import { api, ApiError, getToken, publicApi } from "@/lib/api";
import { getT } from "@/i18n/server";
import { loginHref } from "@/lib/links";
import type { Me, User } from "@/lib/types";
import { Back } from "@/components/Icons";
import PeopleList from "@/components/people/PeopleList";
import type { Person } from "@/components/people/PersonRow";
import styles from "@/components/people/People.module.css";

type List = "seguidores" | "siguiendo";

// Página de seguidores / siguiendo (en móvil; en escritorio el perfil abre lo mismo en un diálogo).
export default async function Seguidores({ username, list }: { username: string; list: List }) {
  const t = await getT();
  const path = `/u/${username}/${list}`;
  if (!(await getToken())) redirect(loginHref(path));
  const name = encodeURIComponent(username);
  const [me, user, first] = await Promise.all([
    publicApi<Me>("/v1/me"),
    api<User>(`/v1/users/${name}`),
    // Cuenta privada que no sigues (v10): 403 private_account → de regreso a su perfil (con el candado).
    api<{ items: Person[]; next_before: number | null }>(`/v1/users/${name}/${list === "seguidores" ? "followers" : "following"}`).catch((e) => {
      if (e instanceof ApiError && e.status === 403) return null;
      throw e;
    }),
  ]);
  if (!first || user.locked) redirect(`/u/${username}`);
  const viewer = me ? { id: me.id, username: me.username } : null;
  const count = { seguidores: user.followers_count, siguiendo: user.following_count };
  const label = { seguidores: t("people.followers"), siguiendo: t("people.following") };

  return (
    <main className={`wrap ${styles.page}`}>
      <div className="page" style={{ gap: 14 }}>
        <div className={styles.pageHead}>
          <Link href={`/u/${username}`} className={styles.back} aria-label={t("people.back")}>
            <Back />
          </Link>
          <span className={styles.pageTitle}>
            <b>{user.display_name || `@${user.username}`}</b>
            <span>@{user.username}</span>
          </span>
        </div>
        <nav className={styles.tabs} aria-label={t("profile.followTabs")} style={{ margin: 0 }}>
          {(["seguidores", "siguiendo"] as List[]).map((l) => (
            <Link key={l} href={`/u/${username}/${l}`} aria-current={l === list ? "page" : undefined} replace>
              <b>{t.n(count[l])}</b>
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
