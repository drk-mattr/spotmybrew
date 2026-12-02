import { publicApi } from "@/lib/api";
import type { Drink } from "@/lib/types";
import Estrellas, { type RateTarget } from "@/screens/Estrellas";

// Paso 2. Si el lugar ya existe, sus bebidas del menú salen como chips extra. ?drink= preselecciona una.
export default async function EstrellasPage({ searchParams }: { searchParams: Promise<RateTarget & { drink?: string }> }) {
  const { name, cafe_id, place_id, address, kind, drink } = await searchParams;
  const menu = cafe_id ? await publicApi<{ items: Drink[] }>(`/v1/cafes/${encodeURIComponent(cafe_id)}/drinks`) : null;
  return (
    <Estrellas
      target={{ name, cafe_id, place_id, address, kind }}
      menu={(menu?.items ?? []).map((d) => d.name)}
      initial={drink ? { value: 0, drink: drink.slice(0, 60) } : undefined}
    />
  );
}
