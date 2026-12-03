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

  # Suspende a `user` y lo anota. No se puede suspender a uno mismo ni a otro admin.
  def self.ban!(admin, user, **details)
    raise NotAllowed, "No puedes suspenderte a ti mismo" if user.id == admin.id
    raise NotAllowed, "No puedes suspender a otro administrador" if user.admin?

    transaction do
      user.ban! unless user.banned?
      log!(admin, "ban_user", user, username: user.username, **details)
    end
  end
end
