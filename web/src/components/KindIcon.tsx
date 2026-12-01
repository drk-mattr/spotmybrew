import type { Kind } from "@/lib/kinds";

// Taza para café, tarro para cerveza. Trazo de 24×24 como el resto de los íconos.
export default function KindIcon({ kind, size = 16, color = "currentColor", width = 2.2 }: { kind: Kind; size?: number; color?: string; width?: number }) {
  return (
    <svg width={size} height={size} viewBox="0 0 24 24" fill="none" stroke={color} strokeWidth={width} strokeLinecap="round" strokeLinejoin="round" aria-hidden="true">
      {kind === "beer" ? (
        <>
          <path d="M6 8h9v11a2 2 0 0 1-2 2H8a2 2 0 0 1-2-2z" />
          <path d="M15 11h2a2 2 0 0 1 2 2v2a2 2 0 0 1-2 2h-2" />
          <path d="M6 8a2.5 2.5 0 0 1 1.5-4.5A3 3 0 0 1 12 3a2.8 2.8 0 0 1 3 3v2" />
          <path d="M9.5 12v5M12 12v5" />
        </>
      ) : (
        <>
          <path d="M4 9h12v6a5 5 0 0 1-5 5H9a5 5 0 0 1-5-5z" />
          <path d="M16 11h1.5a2.5 2.5 0 0 1 0 5H16" />
          <path d="M8 3c-.6.8-.6 1.7 0 2.5M12 3c-.6.8-.6 1.7 0 2.5" />
        </>
      )}
    </svg>
  );
}
