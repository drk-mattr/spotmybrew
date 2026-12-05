module V1
  class ConversationMembersController < ApplicationController
    rescue_from Conversation::NotAllowed, with: ->(e) { render json: { error: e.message }, status: :unprocessable_entity }

    # POST /v1/conversations/:conversation_id/members { user_ids } — solo admins del grupo. → la conversación.
    def create
      conversation = find_member.conversation
      ids = Array(params[:user_ids]).map(&:to_i).uniq
      users = User.where(id: ids).to_a
      if ids.empty? || users.size != ids.size
        return render json: { error: I18n.t("api.conversation_users_required") }, status: :unprocessable_entity
      end

      conversation.add_members!(current_user, users)
      render json: ApiJson.conversations([ conversation.member_for(current_user) ], viewer: current_user, all_members: true).first
    end

    # DELETE /v1/conversations/:conversation_id/members/:username — tú te sales (cualquiera; en un direct es
    # quitarlo de tu lista hasta que haya algo nuevo) o un admin quita a alguien del grupo. → 204
    def destroy
      conversation = find_member.conversation
      user = User.find_by!(username: params[:username].to_s.downcase.delete_prefix("@"))
      conversation.remove_member!(current_user, user)
      Chat.broadcast_removed(user, conversation)
      head :no_content
    end

    private
      def find_member
        current_user.conversation_members.active.includes(:conversation).find_by!(conversation_id: params[:conversation_id])
      end
  end
end
