// Tipos de lugar. El API los llama `kind` (coffee | beer); todo lo que cambia por tipo vive aquí.
export type Kind = "coffee" | "beer";
export const KINDS: Kind[] = ["coffee", "beer"];

export const KIND: Record<Kind, { label: string; noun: string; color: string; drinks: string[] }> = {
  coffee: {
    label: "Café",
    noun: "cafetería",
    color: "#FF6A2B",
    drinks: ["Americano", "Latte", "Cappuccino", "Cold brew", "Otro"],
  },
  beer: {
    label: "Cerveza",
    noun: "cervecería",
    color: "#F2A93B",
    drinks: ["IPA", "Lager", "Stout", "Pale Ale", "Sour", "Otro"],
  },
};

// Cualquier valor desconocido (o ausente, en respuestas viejas) cuenta como café.
export function kindOf(value: string | null | undefined): Kind {
  return value === "beer" ? "beer" : "coffee";
}

export function parseKind(value: string | null | undefined): Kind | null {
  return value === "coffee" || value === "beer" ? value : null;
}
