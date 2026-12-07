# Bloqueo: quien bloquea deja de ver los check-ins y avisos del bloqueado, y se cortan los follows
# y las solicitudes de seguimiento en los dos sentidos. Mientras exista, ninguno de los dos puede seguir al otro.
class Block < ApplicationRecord
  belongs_to :blocker, class_name: "User", inverse_of: :active_blocks
  belongs_to :blocked, class_name: "User"

  validates :blocked_id, uniqueness: { scope: :blocker_id }
  validate :not_self

  after_create :cut_ties

  def self.between?(a, b)
    return false if a.nil? || b.nil?

    where(blocker_id: a.id, blocked_id: b.id).or(where(blocker_id: b.id, blocked_id: a.id)).exists?
  end

  private
    # Deja de seguirse en los dos sentidos y se quitan los likes y reposts entre los dos (con sus avisos);
    # cada uno borrado recalcula el contador de su check-in.
    def cut_ties
      Follow.where(follower_id: blocker_id, followed_id: blocked_id)
        .or(Follow.where(follower_id: blocked_id, followed_id: blocker_id)).destroy_all
      Like.joins(:checkin).where(user_id: blocker_id, checkins: { user_id: blocked_id })
        .or(Like.joins(:checkin).where(user_id: blocked_id, checkins: { user_id: blocker_id })).destroy_all
      Repost.joins(:checkin).where(user_id: blocker_id, checkins: { user_id: blocked_id })
        .or(Repost.joins(:checkin).where(user_id: blocked_id, checkins: { user_id: blocker_id })).destroy_all
      Notification.where(kind: %w[like repost], recipient_id: blocker_id, actor_id: blocked_id)
        .or(Notification.where(kind: %w[like repost], recipient_id: blocked_id, actor_id: blocker_id)).delete_all
      # Solicitudes de seguimiento pendientes en los dos sentidos (v10), con su aviso.
      FollowRequest.where(requester_id: blocker_id, target_id: blocked_id)
        .or(FollowRequest.where(requester_id: blocked_id, target_id: blocker_id)).destroy_all
    end

    def not_self
      errors.add(:blocked, :cannot_block_self) if blocker_id.present? && blocker_id == blocked_id
    end
end
