# Comentario en una calificación (check-in). Solo se puede comentar si el autor los habilitó
# (users.comments_enabled) y no hay bloqueo entre los dos. Avisa al autor (uno por comentario).
class Comment < ApplicationRecord
  include Mentionable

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
  before_update { self.edited_at = Time.current if body_changed? }
  after_save :sync_mentions, if: :saved_change_to_body?
  after_destroy :refresh_count

  # Sin los de usuarios suspendidos ni (con sesión) los de usuarios con bloqueo de por medio.
  scope :visible_to, ->(viewer) { where(user_id: User.without_blocks_with(viewer).select(:id)) }

  # Puede borrarlo su autor, el autor del check-in o un admin.
  def deletable_by?(user)
    return false unless user

    user_id == user.id || checkin.user_id == user.id || user.admin?
  end

  # Solo su autor puede cambiar el texto.
  def editable_by?(user)
    user.present? && user_id == user.id
  end

  private
    def refresh_count
      checkin.refresh_comments_count! unless checkin.destroyed?
    end

    def notify_author
      Notification.deliver(recipient: checkin.user, actor: user, kind: "comment", subject: self, dedupe_window: nil)
    end

    def mention_text = body
    def mention_author = user

    # A quien mencionaron (o al dueño del lugar mencionado), si puede ver la calificación. El autor del
    # check-in ya recibe el aviso de "comment".
    def notify_mentions(mentions)
      Mention.recipients(mentions).each do |recipient|
        next if recipient.id == checkin.user_id
        next unless Checkin.visible_to(recipient).exists?(id: checkin_id)

        Notification.deliver(recipient: recipient, actor: user, kind: "mention", subject: self, dedupe_window: nil)
      end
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
