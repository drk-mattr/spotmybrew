module V1
  class MessagesController < ApplicationController
    PAGE_SIZE = 40

    rate_limit to: 60, within: 1.minute, only: :create, by: -> { Current.user&.id || request.remote_ip },
      with: -> { render json: { error: I18n.t("api.too_many_messages") }, status: :too_many_requests }
    rescue_from Conversation::NotAllowed, with: ->(e) { render json: { error: e.message }, status: :unprocessable_entity }

    # GET /v1/conversations/:conversation_id/messages?before=<id> → { items (nuevos primero), next_before }
    def index
      member = find_member
      scope = Message.visible_to_member(member)
      scope = scope.where(id: ...params[:before].to_i) if params[:before].present?
      messages = scope.with_includes.order(id: :desc).limit(PAGE_SIZE).to_a
      render json: { items: ApiJson.messages(messages, viewer: current_user),
                     next_before: messages.size == PAGE_SIZE ? messages.last.id : nil }
    end

    # POST /v1/conversations/:conversation_id/messages
    # { body } | { photo: signed_id, body? } | { video: signed_id, poster?: signed_id, duration_ms?, body? } | { checkin_id, body? }
    def create
      conversation = find_member.conversation
      message = conversation.post!(current_user, **message_attrs)
      render json: ApiJson.message(Chat.preload_messages([ message ]).first, viewer: current_user), status: :created
    end

    # DELETE /v1/messages/:id — solo el tuyo; queda "Mensaje eliminado".
    def destroy
      message = Message.find(params[:id])
      if message.user_id != current_user.id || message.system?
        return render json: { error: I18n.t("api.cannot_delete_message") }, status: :forbidden
      end

      message.soft_delete!
      head :no_content
    end

    private
      def find_member
        current_user.conversation_members.active.includes(:conversation).find_by!(conversation_id: params[:conversation_id])
      end

      def message_attrs
        attrs = { body: params[:body].to_s }
        if params[:checkin_id].present?
          attrs.merge(kind: "checkin", checkin: Checkin.find(params[:checkin_id]))
        elsif params[:video].present?
          attrs.merge(kind: "video", video: params[:video], poster: params[:poster].presence,
            duration_ms: params[:duration_ms].presence&.to_i)
        elsif params[:photo].present?
          attrs.merge(kind: "photo", photo: params[:photo])
        else
          attrs.merge(kind: "text")
        end
      end
  end
end
