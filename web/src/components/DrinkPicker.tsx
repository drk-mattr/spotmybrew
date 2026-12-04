"use client";

import { useEffect, useId, useMemo, useState } from "react";
import { clientApi } from "@/lib/client";
import { KIND, type Kind } from "@/lib/kinds";
import type { DrinkSuggestion } from "@/lib/types";
import { useT } from "@/i18n/client";

const norm = (s: string) => s.normalize("NFD").replace(/\p{Diacritic}/gu, "").toLowerCase().replace(/\s+/g, " ").trim();

// "¿Qué tomaste?": chips del tipo de lugar + bebidas del menú de ese lugar, y un campo libre con autocompletado.
export default function DrinkPicker({ kind, menu, value, onChange }: { kind: Kind; menu: string[]; value: string | null; onChange: (v: string | null) => void }) {
  const listId = useId();
  const t = useT();
  const chips = useMemo(() => {
    const base = KIND[kind].drinks.filter((d) => d !== "Otro");
    const seen = new Set(base.map(norm));
    const extra = menu.filter((m) => !seen.has(norm(m)) && (seen.add(norm(m)), true)).slice(0, 8);
    return [...extra, ...base];
  }, [kind, menu]);
  const isChip = value != null && chips.some((c) => norm(c) === norm(value));
  const [text, setText] = useState(value && !isChip ? value : "");
  const [suggestions, setSuggestions] = useState<DrinkSuggestion[]>([]);
  const [open, setOpen] = useState(false);
  const [active, setActive] = useState(-1);

  // Autocompletar con lo que ya escribió la gente en todos los lugares (GET /v1/drinks/suggest).
  useEffect(() => {
    const q = text.trim();
    let alive = true;
    const timer = setTimeout(async () => {
      if (q.length < 2) return alive && setSuggestions([]);
      try {
        const res = await clientApi<{ items: DrinkSuggestion[] }>(`/drinks/suggest?${new URLSearchParams({ q, kind })}`);
        if (alive) setSuggestions(res.items.filter((s) => norm(s.name) !== norm(q)).slice(0, 6));
      } catch {
        if (alive) setSuggestions([]);
      }
    }, 200);
    return () => {
      alive = false;
      clearTimeout(timer);
    };
  }, [text, kind]);

  function choose(name: string) {
    setText(chips.some((c) => norm(c) === norm(name)) ? "" : name);
    onChange(name);
    setOpen(false);
    setActive(-1);
  }

  return (
    <div className="drink-picker">
      <div className="chips">
        {chips.map((d) => {
          const on = value != null && norm(value) === norm(d);
          return (
            <button
              key={d}
              type="button"
              className={menu.some((m) => norm(m) === norm(d)) ? "chip menu-chip" : "chip"}
              aria-pressed={on}
              onClick={() => {
                setText("");
                onChange(on ? null : d);
              }}
            >
              {d}
            </button>
          );
        })}
      </div>
      <div className="combo">
        <input
          className="input combo-input"
          role="combobox"
          aria-expanded={open && suggestions.length > 0}
          aria-controls={listId}
          aria-autocomplete="list"
          aria-label={t("rate.otherDrink")}
          placeholder={t("rate.otherDrinkPlaceholder")}
          maxLength={60}
          value={text}
          onChange={(e) => {
            setText(e.target.value);
            onChange(e.target.value.trim() || null);
            setOpen(true);
            setActive(-1);
          }}
          onFocus={() => setOpen(true)}
          onBlur={() => setTimeout(() => setOpen(false), 120)}
          onKeyDown={(e) => {
            if (!open || suggestions.length === 0) return;
            if (e.key === "ArrowDown") {
              e.preventDefault();
              setActive((a) => (a + 1) % suggestions.length);
            } else if (e.key === "ArrowUp") {
              e.preventDefault();
              setActive((a) => (a - 1 + suggestions.length) % suggestions.length);
            } else if (e.key === "Enter" && active >= 0) {
              e.preventDefault();
              choose(suggestions[active].name);
            } else if (e.key === "Escape") {
              e.preventDefault(); // cierra la lista, no la modal de calificar
              setOpen(false);
            }
          }}
        />
        {open && suggestions.length > 0 && (
          <ul id={listId} role="listbox" className="combo-list">
            {suggestions.map((s, i) => (
              <li
                key={s.name}
                role="option"
                aria-selected={i === active}
                onMouseDown={(e) => {
                  e.preventDefault();
                  choose(s.name);
                }}
              >
                <span>{s.name}</span>
                <span className="combo-meta">{t("common.places", { count: s.places_count })}</span>
              </li>
            ))}
          </ul>
        )}
      </div>
    </div>
  );
}
