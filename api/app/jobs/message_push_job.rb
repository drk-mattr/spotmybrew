# Push de un mensaje nuevo a los demás miembros (setting push.message). No se manda si la conversación está
# silenciada, si la persona la está viendo (best effort, por el canal), si bloqueó a quien escribe o si es de
# Desconocidos y ya se le avisó una vez (hasta que conteste). Nunca levanta: los errores quedan en push_deliveries.
class MessagePushJob < ApplicationJob
  queue_as :default

  def perform(message_id)
    message = Message.includes(:conversation, :user).find_by(id: message_id)
    return if message.nil? || message.deleted? || message.system? || message.user.nil? || message.user.banned?

    sender = message.user
    message.conversation.active_members.where.not(user_id: sender.id).includes(:user).find_each do |member|
      recipient = member.user
      next if recipient.banned? || member.muted? || member.viewing? || !recipient.push_enabled?("message")
      next if recipient.blocking?(sender) || !recipient.devices.exists?

      stranger = member.folder == "strangers"
      # Desconocidos: un solo aviso por conversación hasta que contestes (sale de strangers).
      next if stranger && ConversationMember.where(id: member.id, stranger_push_at: nil).update_all(stranger_push_at: Time.current).zero?

      recipient.devices.each do |device|
        locale = Locales.normalize(recipient.locale) || Locales.normalize(device.locale) || Locales.default
        push = I18n.with_locale(locale) { MessageCopy.push(message, recipient, stranger: stranger) }
        Push.deliver(device, push, kind: "message")
      end
    end
  end
end
