import { getT } from "@/i18n/server";
import { PaperPlane } from "@/components/chat/MessagesButton";
import s from "@/components/chat/Chat.module.css";

// Sin conversación abierta: en escritorio, aviso en el panel derecho (en móvil solo se ve la lista).
export default async function MensajesPage() {
  const t = await getT();
  return (
    <div className={s.paneEmpty}>
      <span className={s.emptyIcon} aria-hidden="true">
        <PaperPlane size={30} />
      </span>
      <h2>{t("chat.pickTitle")}</h2>
      <p>{t("chat.pickLead")}</p>
    </div>
  );
}
