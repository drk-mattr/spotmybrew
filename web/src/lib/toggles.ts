"use client";

import { useSyncExternalStore } from "react";

// Estado compartido de likes y favoritos en la página: si el mismo check-in sale en la tarjeta y en el visor
// (o el mismo lugar en la lista y en la ficha), los dos botones cambian juntos. Clave: "like:12", "cafe:3", "drink:9".
type Value = { on: boolean; count?: number };

const values = new Map<string, Value>();
const listeners = new Set<() => void>();
let version = 0;

export function setToggle(key: string, value: Value) {
  values.set(key, value);
  version++;
  listeners.forEach((l) => l());
}

function subscribe(listener: () => void) {
  listeners.add(listener);
  return () => listeners.delete(listener);
}

// Lo que diga el store (si alguien ya lo cambió en esta página) o lo que trajo el servidor.
export function useToggle(key: string, initial: Value): Value {
  useSyncExternalStore(subscribe, () => version, () => 0);
  return values.get(key) ?? initial;
}

export function getToggle(key: string) {
  return values.get(key);
}

// Para listas que filtran por el estado (p. ej. "Mis favoritos"): se vuelven a calcular al cambiar cualquier valor.
export function useTogglesVersion() {
  return useSyncExternalStore(subscribe, () => version, () => 0);
}
