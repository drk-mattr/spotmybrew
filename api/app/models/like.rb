# Like de un usuario a una calificación (check-in). Uno por persona y check-in; no se puede si hay un
# bloqueo entre quien da like y el autor. Avisa al autor (una sola vez por persona y check-in).
class Like < ApplicationRecord
  belongs_to :user
  belongs_to :checkin

  validates :checkin_id, uniqueness: { scope: :user_id }
  validate :not_blocked, on: :create

  after_create :refresh_count
  after_create :notify_author
  after_destroy :refresh_count

  private
    def refresh_count
      checkin.refresh_likes_count! unless checkin.destroyed?
    end

    def notify_author
      Notification.deliver(recipient: checkin.user, actor: user, kind: "like", subject: checkin, dedupe_window: nil)
    end

    def not_blocked
      errors.add(:base, "No puedes dar like a esta calificación") if Block.between?(user, checkin&.user)
    end
end
