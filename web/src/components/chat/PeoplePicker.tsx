"use client";

import { useState } from "react";
import { useT } from "@/i18n/client";
import { usePeopleSearch } from "@/lib/search";
import type { ChatUser } from "@/lib/chat/types";
import Avatar from "../Avatar";
import { Check, Close, Search } from "../Icons";
import s from "./Chat.module.css";

// Buscar personas y elegir varias (chips arriba). `exclude`: ids que no se ofrecen (tú, miembros actuales).
export default function PeoplePicker({
  selected,
  onChange,
  exclude = [],
  max = 49,
  autoFocus = true,
  children,
}: {
  selected: ChatUser[];
  onChange: (users: ChatUser[]) => void;
  exclude?: number[];
  max?: number;
  autoFocus?: boolean;
  // Lo que se muestra mientras no hay búsqueda (p. ej. conversaciones recientes).
  children?: React.ReactNode;
}) {
  const t = useT();
  const [q, setQ] = useState("");
  const { data, loading } = usePeopleSearch(q, 10);
  const results = (data ?? []).filter((u) => !exclude.includes(u.id));
  const isOn = (id: number) => selected.some((u) => u.id === id);
  const toggle = (u: ChatUser) => {
    if (isOn(u.id)) onChange(selected.filter((x) => x.id !== u.id));
    else if (selected.length < max) onChange([...selected, { id: u.id, username: u.username, display_name: u.display_name, avatar_url: u.avatar_url }]);
  };

  return (
    <div className={s.picker}>
      {selected.length > 0 && (
        <ul className={s.chips} aria-label={t("chat.selected")}>
          {selected.map((u) => (
            <li key={u.id}>
              <button type="button" className={s.personChip} onClick={() => toggle(u)} aria-label={t("chat.unselect", { name: u.username ?? u.display_name ?? "" })}>
                <Avatar user={{ ...u, avatar_url: u.avatar_url ?? undefined }} size={22} />
                <span>{u.username ? `@${u.username}` : u.display_name}</span>
                <Close size={14} />
              </button>
            </li>
          ))}
        </ul>
      )}
      <label className={s.searchBox}>
        <Search size={18} />
        <span className="sr-only">{t("chat.searchPeople")}</span>
        <input type="search" value={q} data-autofocus={autoFocus || undefined} onChange={(e) => setQ(e.target.value)} placeholder={t("chat.searchPeople")} autoComplete="off" />
      </label>
      <div className={s.pickList}>
        {q.trim().length < 2 ? (
          children ?? <p className={s.note}>{t("chat.searchHint")}</p>
        ) : loading && !data ? (
          <p className={s.note}>{t("common.loading")}</p>
        ) : results.length === 0 ? (
          <p className={s.note}>{t("chat.noPeople")}</p>
        ) : (
          <ul role="listbox" aria-multiselectable="true" aria-label={t("chat.searchPeople")}>
            {results.map((u) => (
              <li key={u.id}>
                <PickRow on={isOn(u.id)} onClick={() => toggle(u)} disabled={!isOn(u.id) && selected.length >= max}>
                  <Avatar user={u} size={40} />
                  <span className={s.pickMain}>
                    <b>{u.display_name || (u.username ? `@${u.username}` : "")}</b>
                    {u.username && <span>@{u.username}</span>}
                  </span>
                </PickRow>
              </li>
            ))}
          </ul>
        )}
      </div>
    </div>
  );
}

export function PickRow({ on, onClick, disabled, children }: { on: boolean; onClick: () => void; disabled?: boolean; children: React.ReactNode }) {
  return (
    <button type="button" role="option" aria-selected={on} className={s.pickRow} onClick={onClick} disabled={disabled}>
      {children}
      <span className={s.check} aria-hidden="true">
        {on && <Check size={14} width={3} />}
      </span>
    </button>
  );
}
