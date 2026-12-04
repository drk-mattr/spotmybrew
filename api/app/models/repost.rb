# Repost de una calificación ajena. Uno por persona y check-in; no lo tuyo ni si hay bloqueo con el autor.
# Avisa al autor una sola vez por persona y check-in.
class Repost < ApplicationRecord
  belongs_to :user
  belongs_to :checkin

  validates :checkin_id, uniqueness: { scope: :user_id }
  validate :allowed, on: :create

  after_create :refresh_count
  after_create :notify_author
  after_destroy :refresh_count

  private
    def refresh_count
      checkin.refresh_reposts_count! unless checkin.destroyed?
    end

    def notify_author
      Notification.deliver(recipient: checkin.user, actor: user, kind: "repost", subject: checkin, dedupe_window: nil)
    end

    def allowed
      return unless checkin && user

      if checkin.user_id == user_id
        errors.add(:base, :cannot_repost_own)
      elsif Block.between?(user, checkin.user)
        errors.add(:base, :cannot_repost)
      end
    end
end
