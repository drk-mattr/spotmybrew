// Invitaciones (contrato v8): link https://spotmybrew.com/i/<username> y cookie smb_ref con quién te invitó.
export const REF_COOKIE = "smb_ref";
export const REF_MAX_AGE = 60 * 60 * 24 * 30;
export const APP_STORE_ID = "6841725671";
export const APP_STORE_URL = `https://apps.apple.com/app/spotmybrew/id${APP_STORE_ID}`;

// Mismo formato que los @usuario (a-z, 0-9, _; hasta 20). Lo demás se ignora.
export const validRef = (value: unknown): value is string => typeof value === "string" && /^[a-z0-9_]{1,30}$/i.test(value);
