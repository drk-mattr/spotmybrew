# Un canal por usuario (identifier `{"channel":"UserChannel"}`). Emite:
# { type: "message", message, conversation } · { type: "read", conversation_id, user_id, message_id }
# { type: "conversation", conversation } · { type: "conversation_removed", conversation_id }
# { type: "typing", conversation_id, user }.
# El cliente puede mandar `typing { conversation_id }` y `viewing { conversation_id | null }` (la conversación
# abierta en pantalla; no se manda push de ella mientras dure, ConversationMember::VIEWING_TTL; repetirlo cada minuto).
class UserChannel < ApplicationCable::Channel
  def subscribed
    stream_for current_user
  end

  def unsubscribed
    ConversationMember.where(user_id: current_user.id).where.not(viewing_at: nil).update_all(viewing_at: nil)
  end

  def typing(data)
    member = member_for(data)
    Chat.broadcast_typing(member) if member
  end

  def viewing(data)
    scope = ConversationMember.where(user_id: current_user.id)
    member = member_for(data)
    scope.where.not(id: member&.id).where.not(viewing_at: nil).update_all(viewing_at: nil)
    member&.update_columns(viewing_at: Time.current)
  end

  private
    def member_for(data)
      id = data.is_a?(Hash) ? data["conversation_id"] : nil
      return if id.blank?

      ConversationMember.active.find_by(user_id: current_user.id, conversation_id: id.to_i)
    end
end
