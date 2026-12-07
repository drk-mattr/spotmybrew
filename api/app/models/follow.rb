class Follow < ApplicationRecord
  belongs_to :follower, class_name: "User", inverse_of: :active_follows
  belongs_to :followed, class_name: "User", inverse_of: :passive_follows

  validates :followed_id, uniqueness: { scope: :follower_id }
  validate :not_self
  validate :not_blocked, on: :create

  # Seguir automático al aceptar una invitación: el aviso es `invite_joined`, no `follow`.
  attr_accessor :skip_notification

  after_create :notify_followed, unless: :skip_notification

  private
    def notify_followed
      Notification.deliver(recipient: followed, actor: follower, kind: "follow")
    end

    def not_blocked
      errors.add(:base, :cannot_follow) if Block.between?(follower, followed)
    end

    def not_self
      errors.add(:followed, :cannot_follow_self) if follower_id.present? && follower_id == followed_id
    end
end
