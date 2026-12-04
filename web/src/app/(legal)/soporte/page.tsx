import type { Metadata } from "next";
import Link from "next/link";
import { Fragment } from "react";
import LegalPage, { Section, legal } from "@/components/LegalPage";
import { CONTACT_EMAIL } from "@/lib/copy";
import { getT } from "@/i18n/server";
import type { MessageKey } from "@/i18n/translate";

export async function generateMetadata(): Promise<Metadata> {
  const t = await getT();
  return { title: t("support.metaTitle"), description: t("support.metaDescription"), alternates: { canonical: "/soporte" } };
}

// Preguntas en el orden en que salen (textos en support.faq.<id> del diccionario).
const FAQ = ["login", "rate", "addPlace", "report", "block", "username", "language", "comments", "deleteCheckin", "deleteAccount", "age"] as const;

// Formato mínimo de los textos del diccionario: **negritas**, [link](/ruta) y {email}.
function rich(text: string) {
  return text.split(/(\*\*[^*]+\*\*|\[[^\]]+\]\([^)]+\)|\{email\})/g).map((part, i) => {
    if (part === "{email}") return <a key={i} href={`mailto:${CONTACT_EMAIL}`}>{CONTACT_EMAIL}</a>;
    const bold = part.match(/^\*\*(.+)\*\*$/);
    if (bold) return <strong key={i}>{bold[1]}</strong>;
    const link = part.match(/^\[(.+)\]\((.+)\)$/);
    if (link) return <Link key={i} href={link[2]}>{link[1]}</Link>;
    return <Fragment key={i}>{part}</Fragment>;
  });
}

export default async function SoportePage() {
  const t = await getT();
  return (
    <LegalPage eyebrow={t("support.eyebrow")} title={t("support.title")} lead={<>{rich(t("support.lead"))}</>}>
      <div className={legal.cards}>
        <a className={legal.card} href={`mailto:${CONTACT_EMAIL}?subject=${encodeURIComponent(t("support.mailSubject"))}`}>
          <b>{t("support.writeUs")}</b>
          <span>{CONTACT_EMAIL}</span>
        </a>
        <Link className={legal.card} href="/privacidad">
          <b>{t("legal.privacy")}</b>
          <span>{t("support.privacyCard")}</span>
        </Link>
        <Link className={legal.card} href="/terminos">
          <b>{t("legal.terms")}</b>
          <span>{t("support.termsCard")}</span>
        </Link>
      </div>

      <Section id="preguntas" title={t("support.faqTitle")}>
        <div className={legal.faq}>
          {FAQ.map((id, i) => (
            <details key={id} open={i === 0}>
              <summary>{t(`support.faq.${id}.q` as MessageKey)}</summary>
              <div className={legal.answer}>
                {t.raw<string[]>(`support.faq.${id}.a` as MessageKey).map((p, j) => (
                  <p key={j}>{rich(p)}</p>
                ))}
              </div>
            </details>
          ))}
        </div>
      </Section>
    </LegalPage>
  );
}
