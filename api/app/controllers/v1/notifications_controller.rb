module V1
  class NotificationsController < ApplicationController
    PAGE_SIZE = 30

    # unread_count se consulta seguido (la campana hace polling): límite generoso por usuario.
    rate_limit to: 240, within: 1.minute, only: :unread_count, by: -> { Current.user&.id || request.remote_ip },
      with: -> { render json: { error: "Demasiadas solicitudes. Intenta en un momento." }, status: :too_many_requests }
    rate_limit to: 120, within: 1.minute, only: %i[index mark_read], by: -> { Current.user&.id || request.remote_ip },
      with: -> { render json: { error: "Demasiadas solicitudes. Intenta en un momento." }, status: :too_many_requests }

    # GET /v1/notifications?before=<id>
    def index
      scope = current_user.notifications.visible_to(current_user).with_includes
      scope = scope.where(id: ...params[:before].to_i) if params[:before].present?
      records = scope.order(id: :desc).limit(PAGE_SIZE).to_a
      follows = follow_info(records.map(&:actor_id).uniq)

      render json: {
        items: records.map { ApiJson.notification(_1, follows: follows) },
        next_before: records.size == PAGE_SIZE ? records.last.id : nil,
        unread_count: unread_count_value
      }
    end

    # GET /v1/notifications/unread_count
    def unread_count
      render json: { unread_count: unread_count_value }
    end

    # POST /v1/notifications/read { ids: [] } — sin ids marca todas.
    def mark_read
      ids = params.key?(:ids) ? Array(params[:ids]).map(&:to_i) : nil
      current_user.notifications.mark_read(ids)
      render json: { unread_count: unread_count_value }
    end

    private
      def unread_count_value
        current_user.notifications.visible_to(current_user).unread.count
      end

      # Tres consultas para toda la página, no tres por fila.
      def follow_info(actor_ids)
        return { following: Set.new, following_counts: {}, followers_counts: {} } if actor_ids.empty?

        {
          following: current_user.active_follows.where(followed_id: actor_ids).pluck(:followed_id).to_set,
          following_counts: Follow.where(follower_id: actor_ids).group(:follower_id).count,
          followers_counts: Follow.where(followed_id: actor_ids).group(:followed_id).count
        }
      end
  end
end
