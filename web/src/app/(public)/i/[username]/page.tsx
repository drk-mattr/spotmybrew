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

const AppleLogo = () => (
  <svg width="20" height="20" viewBox="0 0 24 24" fill="currentColor" aria-hidden="true">
    <path d="M16.37 12.62c-.02-2.3 1.88-3.4 1.96-3.46-1.07-1.56-2.73-1.78-3.32-1.8-1.41-.14-2.76.83-3.47.83-.72 0-1.82-.81-3-.79-1.54.02-2.96.9-3.75 2.27-1.6 2.78-.41 6.89 1.15 9.14.76 1.1 1.67 2.34 2.86 2.3 1.15-.05 1.58-.74 2.97-.74 1.38 0 1.77.74 2.98.72 1.23-.02 2.01-1.12 2.76-2.23.87-1.28 1.23-2.52 1.25-2.58-.03-.01-2.39-.92-2.41-3.66ZM14.1 5.86c.63-.77 1.06-1.83.94-2.89-.91.04-2.02.61-2.67 1.37-.58.67-1.1 1.76-.96 2.8 1.02.08 2.06-.52 2.69-1.28Z" />
  </svg>
);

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
