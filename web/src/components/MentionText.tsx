import Link from "next/link";
import { mentionHref, splitMentions, type Mention } from "@/lib/mentions";

// Texto con las @menciones como links (personas → perfil, lugares → su página).
export default function MentionText({ text, mentions, onNavigate }: { text: string; mentions?: Mention[]; onNavigate?: () => void }) {
  return (
    <>
      {splitMentions(text, mentions).map((part, i) => {
        if (typeof part === "string") return part;
        const href = mentionHref(part.mention);
        if (!href) return part.text;
        const title = part.mention.type === "cafe" ? part.mention.name : part.mention.display_name || undefined;
        return (
          <Link key={i} href={href} className="mention" title={title} onClick={(e) => { e.stopPropagation(); onNavigate?.(); }}>
            {part.text}
          </Link>
        );
      })}
    </>
  );
}
