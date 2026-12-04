import type { T } from "@/i18n/translate";

// Tipos de lugar. El API los llama `kind` (coffee | beer); todo lo que cambia por tipo vive aquí.
export type Kind = "coffee" | "beer";
export const KINDS: Kind[] = ["coffee", "beer"];

// Nombres traducidos: kindLabel(t, kind) / kindNoun(t, kind) (diccionario "kinds").
export const KIND: Record<Kind, { color: string; drinks: string[] }> = {
  coffee: {
    color: "#FF6A2B",
    drinks: ["Americano", "Latte", "Cappuccino", "Cold brew", "Otro"],
  },
  beer: {
    color: "#F2A93B",
    drinks: ["IPA", "Lager", "Stout", "Pale Ale", "Sour", "Otro"],
  },
};

export const kindLabel = (t: T, kind: Kind) => t(`kinds.${kind}.label`);
export const kindNoun = (t: T, kind: Kind) => t(`kinds.${kind}.noun`);

// Cualquier valor desconocido (o ausente, en respuestas viejas) cuenta como café.
export function kindOf(value: string | null | undefined): Kind {
  return value === "beer" ? "beer" : "coffee";
}

export function parseKind(value: string | null | undefined): Kind | null {
  return value === "coffee" || value === "beer" ? value : null;
}

// Alta manual: hasta dónde puedes mover el pin desde tu ubicación (el API acepta hasta 300 m).
export const ADD_RADIUS_M = 150;
