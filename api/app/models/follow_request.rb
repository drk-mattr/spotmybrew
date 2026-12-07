# Solicitud para seguir una cuenta privada (v10). Al aprobarse se vuelve un Follow y se borra.
class FollowRequest < ApplicationRecord
  belongs_to :requester, class_name: "User", inverse_of: :sent_follow_requests
  belongs_to :target, class_name: "User", inverse_of: :received_follow_requests

  validates :target_id, uniqueness: { scope: :requester_id }
  validate :not_self
  validate :not_blocked, on: :create

  after_create :notify_target
  # Al aprobarse, rechazarse o cancelarse el aviso "quiere seguirte" ya no sirve.
  after_destroy :delete_notification

  # Quien pidió pasa a seguir a la cuenta (sin aviso "follow" para la cuenta: ella aprobó). `notify` manda
  # "follow_accepted" a quien pidió.
  def approve!(notify: true)
    transaction do
      follow = Follow.find_or_initialize_by(follower_id: requester_id, followed_id: target_id)
      if follow.new_record?
        follow.skip_notification = true
        follow.save!
      end
      destroy!
    end
    Notification.deliver(recipient: requester, actor: target, kind: "follow_accepted") if notify
  end

  private
    def notify_target
      Notification.deliver(recipient: target, actor: requester, kind: "follow_request")
    end

    def delete_notification
      Notification.where(kind: "follow_request", recipient_id: target_id, actor_id: requester_id).delete_all
    end

    def not_self
      errors.add(:target, :cannot_follow_self) if requester_id.present? && requester_id == target_id
    end

    def not_blocked
      errors.add(:base, :cannot_follow) if Block.between?(requester, target)
    end
end
