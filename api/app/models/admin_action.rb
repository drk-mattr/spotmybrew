# Bitácora de lo que hace un admin (borrar, banear, aprobar reclamos…). Solo se agrega, nunca se edita.
class AdminAction < ApplicationRecord
  # Acción que un admin no puede hacer (banearse a sí mismo, a otro admin…) → 422.
  class NotAllowed < StandardError; end

  belongs_to :admin, class_name: "User", optional: true

  validates :action, presence: true

  # `target` puede ser un registro (ya borrado o no) o nil; `details` se guarda como jsonb.
  def self.log!(admin, action, target = nil, **details)
    create!(admin: admin, action: action,
      target_type: target&.class&.name, target_id: target&.id, details: details)
  end

  # Borra un check-in (foto, likes, avisos; recalcula stats) y lo anota.
  def self.destroy_checkin!(admin, checkin)
    transaction do
      checkin.destroy!
      log!(admin, "delete_checkin", checkin, user_id: checkin.user_id, cafe_id: checkin.cafe_id,
        rating: checkin.rating.to_f, drink: checkin.drink, note: checkin.note)
    end
  end

  # Borra un comentario (recalcula el contador; borra su aviso) y lo anota.
  def self.destroy_comment!(admin, comment)
    transaction do
      comment.destroy!
      log!(admin, "delete_comment", comment, user_id: comment.user_id, checkin_id: comment.checkin_id, body: comment.body)
    end
  end

  # Borra el contenido de un mensaje reportado (queda "Mensaje eliminado") y lo anota (sin el texto).
  def self.delete_message!(admin, message)
    transaction do
      message.soft_delete!
      log!(admin, "delete_message", message, user_id: message.user_id, conversation_id: message.conversation_id)
    end
  end

  # Borra una story (con su media) y lo anota.
  def self.destroy_story!(admin, story)
    transaction do
      story.destroy!
      log!(admin, "delete_story", story, user_id: story.user_id, media_type: story.media_type)
    end
  end

  # Borra una destacada (sus stories se quedan) y lo anota.
  def self.destroy_highlight!(admin, highlight)
    transaction do
      count = highlight.items.count
      highlight.destroy!
      log!(admin, "delete_highlight", highlight, user_id: highlight.user_id, title: highlight.title, stories_count: count)
    end
  end

  # Suspende a `user` y lo anota. No se puede suspender a uno mismo ni a otro admin.
  def self.ban!(admin, user, **details)
    raise NotAllowed, I18n.t("api.cannot_ban_self") if user.id == admin.id
    raise NotAllowed, I18n.t("api.cannot_ban_admin") if user.admin?

    transaction do
      user.ban! unless user.banned?
      log!(admin, "ban_user", user, username: user.username, **details)
    end
  end
end
