class Follow < ApplicationRecord
  belongs_to :follower, class_name: "User", inverse_of: :active_follows
  belongs_to :followed, class_name: "User", inverse_of: :passive_follows

  validates :followed_id, uniqueness: { scope: :follower_id }
  validate :not_self
  validate :not_blocked, on: :create

  after_create :notify_followed

  private
    def notify_followed
      Notification.deliver(recipient: followed, actor: follower, kind: "follow")
    end

    def not_blocked
      errors.add(:base, "No puedes seguir a este usuario") if Block.between?(follower, followed)
    end

    def not_self
      errors.add(:followed, "no puedes seguirte a ti mismo") if follower_id.present? && follower_id == followed_id
    end
end
