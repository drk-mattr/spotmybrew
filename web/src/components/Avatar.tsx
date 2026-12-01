import { initials } from "@/lib/format";

type Props = {
  user: { username: string | null; display_name: string | null; avatar_url?: string };
  large?: boolean;
};

export default function Avatar({ user, large }: Props) {
  return (
    <div className={large ? "avatar lg" : "avatar"} aria-hidden="true">
      {user.avatar_url ? (
        // eslint-disable-next-line @next/next/no-img-element
        <img src={user.avatar_url} alt="" />
      ) : (
        initials(user)
      )}
    </div>
  );
}
