"use client";

import Link from "next/link";
import { useT } from "@/i18n/client";
import type { Cafe } from "@/lib/types";
import { Check } from "../Icons";

const href = (url: string) => (/^https?:\/\//i.test(url) ? url : `https://${url}`);
const host = (url: string) => url.replace(/^https?:\/\//i, "").replace(/^www\./i, "").replace(/\/$/, "");
const handle = (ig: string) =>
  ig
    .trim()
    .replace(/^https?:\/\/(www\.)?instagram\.com\//i, "")
    .replace(/^@/, "")
    .replace(/\/.*$/, "");

// "Lugar verificado · administrado por @x" (si tiene dueño).
export function Verified({ cafe }: { cafe: Cafe }) {
  const t = useT();
  if (!cafe.claimed && !cafe.owner) return null;
  const u = cafe.owner?.username;
  return (
    <span className="verified">
      <span className="verified-icon" aria-hidden="true">
        <Check size={11} width={3.2} />
      </span>
      {t("owner.verified")}
      {u && (
        <>
          {" · "}
          {t("owner.managedBy")} <Link href={`/u/${u}`}>@{u}</Link>
        </>
      )}
    </span>
  );
}

// Descripción, sitio web, Instagram y teléfono que pone el dueño. Nada si no hay.
export default function PlaceDetails({ cafe }: { cafe: Cafe }) {
  const t = useT();
  const ig = cafe.instagram ? handle(cafe.instagram) : "";
  if (!cafe.description && !cafe.website && !ig && !cafe.phone) return null;
  return (
    <div className="place-details">
      {cafe.description && <p className="place-desc">{cafe.description}</p>}
      {(cafe.website || ig || cafe.phone) && (
        <ul className="place-links">
          {cafe.website && (
            <li>
              <span>{t("owner.website")}</span>
              <a href={href(cafe.website)} target="_blank" rel="noopener noreferrer nofollow">
                {host(cafe.website)}
              </a>
            </li>
          )}
          {ig && (
            <li>
              <span>{t("owner.instagram")}</span>
              <a href={`https://instagram.com/${encodeURIComponent(ig)}`} target="_blank" rel="noopener noreferrer nofollow">
                @{ig}
              </a>
            </li>
          )}
          {cafe.phone && (
            <li>
              <span>{t("owner.phoneLabel")}</span>
              <a href={`tel:${cafe.phone.replace(/[^\d+]/g, "")}`}>{cafe.phone}</a>
            </li>
          )}
        </ul>
      )}
    </div>
  );
}
