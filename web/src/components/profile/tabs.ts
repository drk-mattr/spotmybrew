// Pestañas del perfil (también en la URL: /u/ana?tab=fotos). Sin "use client": la página (servidor) las valida.
export type ProfileTab = "posts" | "fotos" | "favoritos";
export const PROFILE_TABS: ProfileTab[] = ["posts", "fotos", "favoritos"];
