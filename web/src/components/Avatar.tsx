import { initial, initials } from "@/lib/format";

type User = { id?: number; username: string | null; display_name: string | null; avatar_url?: string | null };

// Paletas suaves de los mockups (AN = durazno, MI = verde).
const SOFT = [
  { background: "#F3D9C6", color: "#5A2F17" },
  { background: "#D7E6CF", color: "#2F4A22" },
];

// accent: círculo naranja con una letra en Bricolage (perfil, saludo). Si no, iniciales sobre tono suave.
export default function Avatar({ user, size = 34, accent = false }: { user: User; size?: number; accent?: boolean }) {
  const style = accent
    ? { width: size, height: size, fontSize: size >= 70 ? 34 : 18 }
    : { width: size, height: size, ...SOFT[(user.id ?? 0) % SOFT.length] };
  return (
    <div className={accent ? "avatar accent" : "avatar"} style={style} aria-hidden="true">
      {user.avatar_url ? (
        // eslint-disable-next-line @next/next/no-img-element
        <img src={user.avatar_url} alt="" />
      ) : accent ? (
        initial(user)
      ) : (
        initials(user)
      )}
    </div>
  );
}
