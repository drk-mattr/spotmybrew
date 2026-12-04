# Comentario en una calificación (check-in). Solo se puede comentar si el autor los habilitó
# (users.comments_enabled) y no hay bloqueo entre los dos. Avisa al autor (uno por comentario).
class Comment < ApplicationRecord
  BODY_MAX = 500

  belongs_to :checkin
  belongs_to :user
  has_many :notifications, as: :subject, dependent: :delete_all
  # Los reportes se quedan al borrar el comentario (el admin los ve con target null).
  has_many :reports, as: :target, dependent: nil

  normalizes :body, with: ->(body) { body.to_s.strip }

  validates :body, presence: true, length: { maximum: BODY_MAX }
  validate :allowed, on: :create

  after_create :refresh_count
  after_create :notify_author
  after_destroy :refresh_count

  # Sin los de usuarios suspendidos ni (con sesión) los de usuarios con bloqueo de por medio.
  scope :visible_to, ->(viewer) { where(user_id: User.without_blocks_with(viewer).select(:id)) }

  # Puede borrarlo su autor, el autor del check-in o un admin.
  def deletable_by?(user)
    return false unless user

    user_id == user.id || checkin.user_id == user.id || user.admin?
  end

  private
    def refresh_count
      checkin.refresh_comments_count! unless checkin.destroyed?
    end

    def notify_author
      Notification.deliver(recipient: checkin.user, actor: user, kind: "comment", subject: self, dedupe_window: nil)
    end

    def allowed
      return unless checkin && user

      if !checkin.user.comments_enabled?
        errors.add(:base, :comments_disabled)
      elsif Block.between?(user, checkin.user)
        errors.add(:base, :cannot_comment)
      end
    end
end
