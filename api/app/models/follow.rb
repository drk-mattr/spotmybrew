class Follow < ApplicationRecord
  belongs_to :follower, class_name: "User", inverse_of: :active_follows
  belongs_to :followed, class_name: "User", inverse_of: :passive_follows

  validates :followed_id, uniqueness: { scope: :follower_id }
  validate :not_self

  private
    def not_self
      errors.add(:followed, "no puedes seguirte a ti mismo") if follower_id.present? && follower_id == followed_id
    end
end
