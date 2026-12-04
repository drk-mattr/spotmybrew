# Manda el push de un aviso nuevo a todos los dispositivos del destinatario, en su idioma.
# Nunca levanta: los errores quedan en push_deliveries.
class PushJob < ApplicationJob
  queue_as :default

  def perform(notification_id)
    notification = Notification.includes(:actor, :recipient).find_by(id: notification_id)
    return unless notification

    recipient = notification.recipient
    return unless recipient.push_enabled?(notification.kind)
    return if recipient.banned? || notification.actor.banned? || recipient.blocking?(notification.actor)

    recipient.devices.each do |device|
      locale = Locales.normalize(recipient.locale) || Locales.normalize(device.locale) || Locales.default
      message = I18n.with_locale(locale) { NotificationCopy.message(notification) }
      return unless message

      Push.deliver(device, message, notification: notification)
    end
  end
end
