import type { Metadata } from "next";
import Link from "next/link";
import { headers } from "next/headers";
import { notFound } from "next/navigation";
import { getToken, publicApi } from "@/lib/api";
import type { User } from "@/lib/types";
import { APP_STORE_URL } from "@/lib/invite";
import { getT } from "@/i18n/server";
import Avatar from "@/components/Avatar";
import { Arrow } from "@/components/Icons";
import { AppleLogo } from "@/components/AppDownload";
import SetRef from "./SetRef";

type Props = { params: Promise<{ username: string }> };

// Usuario inexistente o baneado: el API regresa 404 y aquí no hay invitación.
const loadUser = (username: string) => publicApi<User>(`/v1/users/${encodeURIComponent(username)}`);

export async function generateMetadata({ params }: Props): Promise<Metadata> {
  const { username } = await params;
  const user = await loadUser(username);
  if (!user?.username) return { robots: { index: false } };
  const t = await getT();
  const title = t("invite.metaTitle", { user: user.username });
  const description = t("invite.lead");
  // La imagen la pone opengraph-image.tsx de esta ruta (nombre y foto).
  return { title: { absolute: title }, description, robots: { index: false }, alternates: { canonical: `/i/${user.username}` }, openGraph: { title, description, type: "website" }, twitter: { card: "summary_large_image", title, description } };
}

// Link de invitación (contrato v8): https://spotmybrew.com/i/<username>. Con la app instalada en iPhone lo abre
// la app (universal link); si no, esta página: App Store y, fuera de iPhone, "Usar en la web".
export default async function InvitePage({ params }: Props) {
  const { username } = await params;
  const [user, token, h, t] = await Promise.all([loadUser(username), getToken(), headers(), getT()]);
  if (!user?.username) notFound();

  const ios = /iPhone|iPad|iPod/i.test(h.get("user-agent") ?? "");
  const name = user.display_name || user.username;

  return (
    <main className="wrap invite">
      {!token && <SetRef username={user.username} />}
      <section className="invite-card">
        <Avatar user={user} size={96} accent />
        <h1 className="h1 invite-title">{t("invite.title", { user: user.username })}</h1>
        <p className="invite-name">{name}</p>
        <div className="invite-stats">
          <div>
            <b>{t.n(user.checkins_count)}</b>
            <span>{t("profile.checkins")}</span>
          </div>
          <div>
            <b>{t.n(user.cafes_count)}</b>
            <span>{t("invite.places")}</span>
          </div>
        </div>
        <p className="invite-lead">{t("invite.lead")}</p>
        <div className="invite-actions">
          <a href={APP_STORE_URL} className="btn">
            <AppleLogo />
            {t("invite.appStore")}
          </a>
          {token ? (
            <Link href={`/u/${user.username}`} className="btn dark">
              {t("invite.seeProfile", { user: user.username })}
              <Arrow />
            </Link>
          ) : (
            !ios && (
              <Link href="/entrar" className="btn dark">
                {t("invite.useWeb")}
                <Arrow />
              </Link>
            )
          )}
        </div>
        {!token && <p className="invite-note">{t("invite.note", { user: user.username })}</p>}
      </section>
    </main>
  );
}
