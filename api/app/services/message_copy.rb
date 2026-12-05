# Texto del push de un mensaje, en el idioma actual. Título = nombre del grupo o de quien escribe; cuerpo =
# "@ana: texto…" (o foto/video/calificación). De Desconocidos, sin el texto: "@ana te mandó un mensaje".
module MessageCopy
  extend self

  PREVIEW = 120

  def push(message, recipient, stranger: false)
    conversation = message.conversation
    sender = message.user
    Push::Message.new(
      title: title(conversation, sender),
      body: stranger ? I18n.t("push.message_stranger", actor: handle(sender)) : body(message),
      badge: recipient.badge_count,
      data: { kind: "message", conversation_id: conversation.id, message_id: message.id,
              target: { type: "conversation", id: conversation.id } }
    )
  end

  def title(conversation, sender)
    return sender.display_name.presence || "@#{handle(sender)}" if conversation.direct?

    conversation.title.presence || I18n.t("chat.group")
  end

  def body(message)
    actor = handle(message.user)
    text = message.body.to_s.squish.truncate(PREVIEW, omission: "…")
    case message.kind
    when "photo" then I18n.t("push.message_photo", actor: actor)
    when "video" then I18n.t("push.message_video", actor: actor)
    when "checkin" then I18n.t("push.message_checkin", actor: actor)
    when "story_reply" then I18n.t("push.message_story_reply", actor: actor, text: text)
    else I18n.t("push.message_text", actor: actor, text: text)
    end
  end

  private
    def handle(user)
      user.username || user.display_name.to_s
    end
end
