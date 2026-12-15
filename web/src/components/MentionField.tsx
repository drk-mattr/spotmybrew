"use client";

import { useEffect, useId, useRef, useState, type KeyboardEvent, type RefObject, type TextareaHTMLAttributes } from "react";
import { useT } from "@/i18n/client";
import { clientApi } from "@/lib/client";
import { KIND, kindOf } from "@/lib/kinds";
import { activeMention, insertMention, type MentionSuggestion } from "@/lib/mentions";
import Avatar from "./Avatar";
import KindIcon from "./KindIcon";
import s from "./MentionField.module.css";

type Props = Omit<TextareaHTMLAttributes<HTMLTextAreaElement>, "value" | "onChange"> & {
  value: string;
  onValueChange: (value: string) => void;
  inputRef?: RefObject<HTMLTextAreaElement | null>;
  // Dónde sale la lista: arriba (composer pegado abajo) o abajo del campo.
  placement?: "above" | "below";
  wrapClassName?: string;
};

// <textarea> con autocompletado de @menciones (contrato v11): al escribir "@ca" sugiere personas y lugares;
// flechas + Enter/Tab o clic para elegir, Esc para cerrar.
export default function MentionField({ value, onValueChange, inputRef, placement = "above", wrapClassName, onKeyDown, ...rest }: Props) {
  const t = useT();
  const own = useRef<HTMLTextAreaElement>(null);
  const ref = inputRef ?? own;
  const listId = useId();
  const [active, setActive] = useState<{ query: string; start: number } | null>(null);
  const [items, setItems] = useState<MentionSuggestion[]>([]);
  const [sel, setSel] = useState(0);
  const [closedAt, setClosedAt] = useState<number | null>(null);

  useEffect(() => {
    if (!active || active.query.length === 0) return;
    const ctrl = new AbortController();
    const timer = setTimeout(() => {
      clientApi<{ items: MentionSuggestion[] }>(`/mentions/suggestions?q=${encodeURIComponent(active.query)}`, { signal: ctrl.signal })
        .then((r) => {
          setItems(r.items);
          setSel(0);
        })
        .catch(() => {});
    }, 150);
    return () => {
      clearTimeout(timer);
      ctrl.abort();
    };
  }, [active]);

  function track(text: string, caret: number) {
    const next = activeMention(text, caret);
    if (!next || next.start === closedAt) {
      setActive(null);
      setItems([]);
      return;
    }
    setClosedAt(null);
    setActive((prev) => (prev && prev.query === next.query && prev.start === next.start ? prev : next));
    if (next.query.length === 0) setItems([]);
  }

  function pick(item: MentionSuggestion) {
    const el = ref.current;
    if (!active || !el) return;
    const { text, caret } = insertMention(value, active.start, el.selectionStart ?? value.length, item.handle);
    onValueChange(text);
    setActive(null);
    setItems([]);
    requestAnimationFrame(() => {
      el.focus();
      el.setSelectionRange(caret, caret);
    });
  }

  const open = active != null && items.length > 0;

  function keyDown(e: KeyboardEvent<HTMLTextAreaElement>) {
    if (open && !e.nativeEvent.isComposing) {
      if (e.key === "ArrowDown" || e.key === "ArrowUp") {
        e.preventDefault();
        setSel((i) => (i + (e.key === "ArrowDown" ? 1 : items.length - 1)) % items.length);
        return;
      }
      if (e.key === "Enter" || e.key === "Tab") {
        e.preventDefault();
        pick(items[sel]);
        return;
      }
      if (e.key === "Escape") {
        e.preventDefault();
        e.stopPropagation();
        setClosedAt(active.start);
        setActive(null);
        setItems([]);
        return;
      }
    }
    onKeyDown?.(e);
  }

  return (
    <div className={`${s.wrap} ${wrapClassName ?? ""}`}>
      <textarea
        {...rest}
        ref={ref}
        value={value}
        role="combobox"
        aria-autocomplete="list"
        aria-expanded={open}
        aria-controls={open ? listId : undefined}
        aria-activedescendant={open ? `${listId}-${sel}` : undefined}
        onChange={(e) => {
          onValueChange(e.target.value);
          track(e.target.value, e.target.selectionStart ?? e.target.value.length);
        }}
        onSelect={(e) => track(e.currentTarget.value, e.currentTarget.selectionStart ?? 0)}
        onBlur={() => setTimeout(() => setItems([]), 150)}
        onKeyDown={keyDown}
      />
      {open && (
        <ul id={listId} role="listbox" aria-label={t("mentions.suggestions")} className={`${s.list} ${placement === "below" ? s.below : ""}`}>
          {items.map((item, i) => (
            <li key={`${item.type}-${item.handle}`} role="presentation">
              <button
                type="button"
                id={`${listId}-${i}`}
                role="option"
                aria-selected={i === sel}
                className={s.item}
                onMouseDown={(e) => e.preventDefault()}
                onClick={() => pick(item)}
              >
                {item.type === "user" ? (
                  <Avatar user={{ username: item.username, display_name: item.display_name, avatar_url: item.avatar_url }} size={30} />
                ) : (
                  <span className={s.icon} style={{ ["--k" as string]: KIND[kindOf(item.kind)].color }} aria-hidden="true">
                    <KindIcon kind={kindOf(item.kind)} size={16} width={2} />
                  </span>
                )}
                <span className={s.main}>
                  <b>@{item.handle}</b>
                  <span>{item.type === "user" ? item.display_name || t("mentions.person") : [item.name, item.city_name].filter(Boolean).join(" · ")}</span>
                </span>
              </button>
            </li>
          ))}
        </ul>
      )}
    </div>
  );
}
