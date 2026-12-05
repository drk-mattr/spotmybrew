import Image from "next/image";
import { BRAND } from "@/lib/copy";

// Logo oficial de SpotMyBrew (store/brand). `circle`: el sello redondo negro con letras amarillas;
// `wordmark`: solo las letras (fondo transparente, ancho ≈ 1.85 × alto). Archivos en public/brand/.
// `decorative`: cuando ya hay texto o aria-label con el nombre al lado (alt vacío para no repetirlo).
type Props = { size?: number; variant?: "circle" | "wordmark"; decorative?: boolean; className?: string; eager?: boolean };

const WORDMARK_RATIO = 480 / 259;

export default function BrandLogo({ size = 32, variant = "circle", decorative = false, className, eager }: Props) {
  const wordmark = variant === "wordmark";
  // Ya vienen a la medida (hasta 3x) y optimizados: sin el optimizador de imágenes de Next (en Cloudflare no lo hay).
  const src = wordmark ? "/brand/wordmark.png" : size <= 32 ? "/brand/logo-circle-96.png" : size <= 64 ? "/brand/logo-circle-192.png" : "/brand/logo-circle-512.png";
  return (
    <Image
      src={src}
      width={wordmark ? Math.round(size * WORDMARK_RATIO) : size}
      height={size}
      alt={decorative ? "" : BRAND}
      className={className}
      loading={eager ? "eager" : undefined}
      unoptimized
      draggable={false}
      style={{ flex: "none", display: "block" }}
    />
  );
}
