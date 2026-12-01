import Estrellas, { type RateTarget } from "@/screens/Estrellas";

export default async function EstrellasPage({ searchParams }: { searchParams: Promise<RateTarget> }) {
  const { name, cafe_id, place_id, address, kind } = await searchParams;
  return <Estrellas target={{ name, cafe_id, place_id, address, kind }} />;
}
