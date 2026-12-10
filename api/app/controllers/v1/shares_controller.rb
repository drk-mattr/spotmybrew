module V1
  # Compartir una calificación por chat.
  class SharesController < ApplicationController
    MAX_TARGETS = 20

    rate_limit to: 20, within: 1.minute, by: -> { Current.user&.id || request.remote_ip },
      with: -> { render json: { error: I18n.t("api.too_many_messages") }, status: :too_many_requests }
    rescue_from Conversation::NotAllowed, with: ->(e) { render json: { error: e.message }, status: :unprocessable_entity }

    # POST /v1/checkins/:id/share { usernames: [], conversation_ids: [], body? } — un mensaje `checkin` a cada
    # persona (direct, la existente o una nueva) y a cada conversación. → { conversation_ids }
    # `user_ids` (ids numéricos) se sigue aceptando para apps anteriores; las nuevas mandan `usernames`.
    # Todo o nada: si alguien no se puede (bloqueo, suspendido, no eres miembro) no se manda ninguno.
    def create
      checkin = Checkin.visible_both_ways(current_user).find_by_param!(params[:id])
      users, requested = users_from_params
      conversation_ids = Array(params[:conversation_ids]).map(&:to_i).uniq
      return error(I18n.t("api.share_targets_required")) if requested.zero? && conversation_ids.empty?
      return error(I18n.t("api.too_many_share_targets", count: MAX_TARGETS)) if requested + conversation_ids.size > MAX_TARGETS
      return error(I18n.t("api.cannot_message")) if users.size != requested || users.any? { !messageable?(_1) }

      conversations = conversation_ids.map do |id|
        current_user.conversation_members.active.includes(:conversation).find_by!(conversation_id: id).conversation
      end

      sent = Conversation.transaction do
        conversations += users.map { Conversation.direct_between!(current_user, _1) }
        conversations.uniq.each { _1.post!(current_user, kind: "checkin", checkin: checkin, body: params[:body].to_s) }
      end
      render json: { conversation_ids: sent.map(&:id) }, status: :created
    end

    private
      def messageable?(user)
        !user.banned? && user.username.present? && !Block.between?(current_user, user)
      end

      def error(message)
        render json: { error: message }, status: :unprocessable_entity
      end
  end
end
