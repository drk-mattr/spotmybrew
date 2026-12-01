import { api } from "@/lib/api";
import type { Cafe } from "@/lib/types";
import Listo from "@/screens/Listo";

function num(v?: string) {
  const n = v ? Number(v) : NaN;
  return Number.isFinite(n) ? n : null;
}

export default async function ListoPage({ searchParams }: { searchParams: Promise<{ cafe?: string; n?: string; r?: string }> }) {
  const { cafe: cafeId, n, r } = await searchParams;
  const cafe = cafeId ? await api<Cafe>(`/v1/cafes/${encodeURIComponent(cafeId)}`) : null;
  return <Listo cafe={cafe} count={num(n)} mine={num(r)} />;
}
