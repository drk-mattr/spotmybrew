module V1
  class NotificationsController < ApplicationController
    PAGE_SIZE = 30

    # unread_count se consulta seguido (la campana hace polling): límite generoso por usuario.
    rate_limit to: 240, within: 1.minute, only: :unread_count, by: -> { Current.user&.id || request.remote_ip },
      with: -> { render json: { error: I18n.t("api.too_many_requests") }, status: :too_many_requests }
    rate_limit to: 120, within: 1.minute, only: %i[index mark_read destroy destroy_all], by: -> { Current.user&.id || request.remote_ip },
      with: -> { render json: { error: I18n.t("api.too_many_requests") }, status: :too_many_requests }

    # GET /v1/notifications?before=<id>
    def index
      scope = current_user.notifications.visible_to(current_user).with_includes
      scope = scope.where(id: ...params[:before].to_i) if params[:before].present?
      records = scope.order(id: :desc).limit(PAGE_SIZE).to_a
      preload_checkin_subjects(records)
      follows = follow_info(records)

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

    # DELETE /v1/notifications/:id — borra un aviso mío. Una solicitud de seguir sigue pendiente aunque se borre.
    def destroy
      current_user.notifications.find(params[:id]).delete
      render json: { unread_count: unread_count_value }
    end

    # DELETE /v1/notifications — borra todos mis avisos. Con `up_to` (id), solo hasta ese, para no llevarse
    # los que llegaron después de abrir la lista.
    def destroy_all
      scope = current_user.notifications
      scope = scope.where(id: ..params[:up_to].to_i) if params[:up_to].present?
      scope.delete_all
      render json: { unread_count: unread_count_value }
    end

    private
      def unread_count_value
        current_user.notifications.visible_to(current_user).unread.count
      end

      # El lugar y la foto de los check-ins de los avisos (directos o de un comentario), en pocas consultas.
      def preload_checkin_subjects(records)
        comments = records.filter_map { _1.subject if _1.subject.is_a?(Comment) }
        ActiveRecord::Associations::Preloader.new(records: comments, associations: :checkin).call
        checkins = records.filter_map { _1.subject if _1.subject.is_a?(Checkin) } + comments.map(&:checkin)
        ActiveRecord::Associations::Preloader.new(records: checkins, associations: [ :cafe, { photo_attachment: :blob } ]).call
        claims = records.filter_map { _1.subject if _1.subject.is_a?(CafeClaim) }
        ActiveRecord::Associations::Preloader.new(records: claims, associations: :cafe).call
      end

      # Unas pocas consultas para toda la página, no por fila.
      # `requested` solo hace falta con actores privados y `request_ids` con avisos `follow_request` (v10).
      def follow_info(records)
        actor_ids = records.map(&:actor_id).uniq
        return { following: Set.new, following_counts: {}, followers_counts: {} } if actor_ids.empty?

        private_ids = records.map(&:actor).select(&:private?).map(&:id).uniq
        request_actor_ids = records.select { _1.kind == "follow_request" }.map(&:actor_id).uniq
        {
          following: current_user.active_follows.where(followed_id: actor_ids).pluck(:followed_id).to_set,
          requested: private_ids.any? ? current_user.sent_follow_requests.where(target_id: private_ids).pluck(:target_id).to_set : Set.new,
          request_ids: request_actor_ids.any? ? current_user.received_follow_requests.where(requester_id: request_actor_ids).pluck(:requester_id, :id).to_h : {},
          following_counts: Follow.where(follower_id: actor_ids).group(:follower_id).count,
          followers_counts: Follow.where(followed_id: actor_ids).group(:followed_id).count
        }
      end
  end
end
