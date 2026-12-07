// Íconos de los mockups Night Roast (trazos de 24×24).
type P = { size?: number; color?: string; width?: number };

const base = (size: number, color: string, width: number) => ({
  width: size,
  height: size,
  viewBox: "0 0 24 24",
  fill: "none",
  stroke: color,
  strokeWidth: width,
  strokeLinecap: "round" as const,
  strokeLinejoin: "round" as const,
  "aria-hidden": true,
});

export const Arrow = ({ size = 20, color = "currentColor", width = 2.4 }: P) => (
  <svg {...base(size, color, width)}><path d="M5 12h14M13 6l6 6-6 6" /></svg>
);
export const Back = ({ size = 20, color = "currentColor", width = 2.2 }: P) => (
  <svg {...base(size, color, width)}><path d="m15 6-6 6 6 6" /></svg>
);
export const Close = ({ size = 20, color = "currentColor", width = 2.2 }: P) => (
  <svg {...base(size, color, width)}><path d="M6 6l12 12M18 6 6 18" /></svg>
);
export const Plus = ({ size = 18, color = "currentColor", width = 2.2 }: P) => (
  <svg {...base(size, color, width)}><path d="M12 5v14M5 12h14" /></svg>
);
export const Search = ({ size = 20, color = "var(--muted)", width = 2 }: P) => (
  <svg {...base(size, color, width)}><circle cx="11" cy="11" r="7" /><path d="m20 20-4-4" /></svg>
);
export const Camera = ({ size = 20, color = "currentColor", width = 2 }: P) => (
  <svg {...base(size, color, width)}><path d="M4 8h3l2-3h6l2 3h3v11H4z" /><circle cx="12" cy="13" r="3.5" /></svg>
);
export const Pencil = ({ size = 20, color = "currentColor", width = 2 }: P) => (
  <svg {...base(size, color, width)}><path d="M4 20h4L19 9l-4-4L4 16z" /></svg>
);
export const Check = ({ size = 20, color = "currentColor", width = 2.4 }: P) => (
  <svg {...base(size, color, width)}><path d="m5 12.5 4.5 4.5L19 7.5" /></svg>
);
export const Pin = ({ size = 18, color = "currentColor", width = 2 }: P) => (
  <svg {...base(size, color, width)}><path d="M12 21s-7-6.5-7-12a7 7 0 0 1 14 0c0 5.5-7 12-7 12z" /><circle cx="12" cy="9" r="2.5" /></svg>
);
export const ColdBrew = ({ size = 34, color = "#9FC3D9", width = 1.8 }: P) => (
  <svg {...base(size, color, width)}><path d="M6 4h12l-1.5 16h-9z" /><path d="M6.5 9h11" /><path d="M10 13l1 3M14 12l-1 4" /></svg>
);
export const Cup = ({ size = 34, color = "#F3D9C6", width = 1.8 }: P) => (
  <svg {...base(size, color, width)}><path d="M4 9h13v5a5 5 0 0 1-5 5H9a5 5 0 0 1-5-5z" /><path d="M17 11h1.5a2.5 2.5 0 0 1 0 5H17" /><path d="M8 3c-.8 1.2.8 2.3 0 3.5M12 3c-.8 1.2.8 2.3 0 3.5" /></svg>
);

// Latte con corazón (hero de Entrar).
export function LatteArt({ size = 440 }: { size?: number }) {
  return (
    <svg viewBox="0 0 200 200" width={size} height={size} aria-hidden="true">
      <circle cx="100" cy="100" r="98" fill="#2A211B" />
      <circle cx="100" cy="100" r="86" fill="#E9DCCB" />
      <circle cx="100" cy="100" r="72" fill="#5A2F17" />
      <circle cx="100" cy="100" r="66" fill="#9A5A2B" />
      <path d="M100 146C56 116 58 76 82 73c11-1 18 8 18 15 0-7 7-16 18-15 24 3 26 43-18 73z" fill="#F3E3CC" />
      <path d="M100 128c-24-17-23-38-10-40 6 0 10 5 10 9 0-4 4-9 10-9 13 2 14 23-10 40z" fill="#9A5A2B" />
    </svg>
  );
}
export const Bell = ({ size = 22, color = "currentColor", width = 2 }: P) => (
  <svg {...base(size, color, width)}><path d="M6 9a6 6 0 0 1 12 0c0 5 2 6.5 2 6.5H4S6 14 6 9" /><path d="M10 19.5a2.2 2.2 0 0 0 4 0" /></svg>
);
// Like (corazón) y favoritos (marcador). `filled` rellena la figura.
export const Heart = ({ size = 20, color = "currentColor", width = 2, filled = false }: P & { filled?: boolean }) => (
  <svg {...base(size, color, width)} fill={filled ? color : "none"}><path d="M12 20s-7.5-4.6-7.5-10.2A4.3 4.3 0 0 1 12 7.2a4.3 4.3 0 0 1 7.5 2.6C19.5 15.4 12 20 12 20z" /></svg>
);
export const Bookmark = ({ size = 20, color = "currentColor", width = 2, filled = false }: P & { filled?: boolean }) => (
  <svg {...base(size, color, width)} fill={filled ? color : "none"}><path d="M6.5 3.5h11v17l-5.5-4-5.5 4z" /></svg>
);
export const Target = ({ size = 20, color = "currentColor", width = 2.2 }: P) => (
  <svg {...base(size, color, width)}><circle cx="12" cy="12" r="7" /><circle cx="12" cy="12" r="2.5" fill={color} stroke="none" /><path d="M12 2v3M12 19v3M2 12h3M19 12h3" /></svg>
);
export const Globe = ({ size = 20, color = "currentColor", width = 2 }: P) => (
  <svg {...base(size, color, width)}><circle cx="12" cy="12" r="9" /><path d="M3 12h18M12 3c2.5 2.6 3.8 5.6 3.8 9s-1.3 6.4-3.8 9c-2.5-2.6-3.8-5.6-3.8-9S9.5 5.6 12 3z" /></svg>
);
export const Comment = ({ size = 20, color = "currentColor", width = 2 }: P) => (
  <svg {...base(size, color, width)}><path d="M4 5.5A1.5 1.5 0 0 1 5.5 4h13A1.5 1.5 0 0 1 20 5.5v10a1.5 1.5 0 0 1-1.5 1.5H10l-4.5 3.5V17h0A1.5 1.5 0 0 1 4 15.5z" /></svg>
);
export const Repost = ({ size = 20, color = "currentColor", width = 2 }: P) => (
  <svg {...base(size, color, width)}><path d="M4 11V9a3 3 0 0 1 3-3h12M16 3l3 3-3 3M20 13v2a3 3 0 0 1-3 3H5M8 21l-3-3 3-3" /></svg>
);
export const Gear = ({ size = 20, color = "currentColor", width = 2 }: P) => (
  <svg {...base(size, color, width)}><circle cx="12" cy="12" r="3" /><path d="M19.4 15a1.7 1.7 0 0 0 .3 1.8l.1.1a2 2 0 1 1-2.8 2.8l-.1-.1a1.7 1.7 0 0 0-1.8-.3 1.7 1.7 0 0 0-1 1.5V21a2 2 0 1 1-4 0v-.1a1.7 1.7 0 0 0-1.1-1.5 1.7 1.7 0 0 0-1.8.3l-.1.1a2 2 0 1 1-2.8-2.8l.1-.1a1.7 1.7 0 0 0 .3-1.8 1.7 1.7 0 0 0-1.5-1H3a2 2 0 1 1 0-4h.1a1.7 1.7 0 0 0 1.5-1.1 1.7 1.7 0 0 0-.3-1.8l-.1-.1a2 2 0 1 1 2.8-2.8l.1.1a1.7 1.7 0 0 0 1.8.3H9a1.7 1.7 0 0 0 1-1.5V3a2 2 0 1 1 4 0v.1a1.7 1.7 0 0 0 1 1.5 1.7 1.7 0 0 0 1.8-.3l.1-.1a2 2 0 1 1 2.8 2.8l-.1.1a1.7 1.7 0 0 0-.3 1.8V9a1.7 1.7 0 0 0 1.5 1H21a2 2 0 1 1 0 4h-.1a1.7 1.7 0 0 0-1.5 1z" /></svg>
);
export const Star = ({ size = 20, color = "currentColor" }: P) => (
  <svg width={size} height={size} viewBox="0 0 24 24" fill={color} aria-hidden="true"><path d="m12 2.5 2.9 6 6.6.9-4.8 4.6 1.2 6.5L12 17.4l-5.9 3.1 1.2-6.5L2.5 9.4l6.6-.9z" /></svg>
);
export const Lock = ({ size = 20, color = "currentColor", width = 2 }: P) => (
  <svg {...base(size, color, width)}><rect x="5" y="11" width="14" height="10" rx="2" /><path d="M8 11V7a4 4 0 0 1 8 0v4" /></svg>
);
