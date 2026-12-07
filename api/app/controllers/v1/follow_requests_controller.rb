module V1
  # Solicitudes para seguir tu cuenta privada (v10).
  class FollowRequestsController < ApplicationController
    PAGE_SIZE = 30

    rate_limit to: 120, within: 1.minute, by: -> { Current.user&.id || request.remote_ip },
      with: -> { render json: { error: I18n.t("api.too_many_requests") }, status: :too_many_requests }

    # GET /v1/me/follow_requests?before=<id> → { items: [{ id, user, created_at }], next_before }, más recientes
    # primero, de 30 en 30. Sin solicitudes de cuentas suspendidas.
    def index
      scope = current_user.received_follow_requests.where(requester_id: User.not_banned.select(:id))
      scope = scope.where(id: ...params[:before].to_i) if params[:before].present?
      requests = scope.includes(requester: { avatar_attachment: :blob }).order(id: :desc).limit(PAGE_SIZE).to_a
      users = ApiJson.users(requests.map(&:requester), viewer: current_user)
      render json: {
        items: requests.zip(users).map { |request, user| { id: request.id, user: user, created_at: request.created_at.iso8601 } },
        next_before: requests.size == PAGE_SIZE ? requests.last.id : nil
      }
    end

    # POST /v1/me/follow_requests/:id/approve → { ok: true, user } (user = quien pidió, que ya te sigue).
    def approve
      request = find_request
      request.approve!
      render json: { ok: true, user: ApiJson.user(request.requester.reload, viewer: current_user) }
    end

    # POST /v1/me/follow_requests/:id/decline (o DELETE /v1/me/follow_requests/:id) → { ok: true }. Sin aviso.
    def decline
      find_request.destroy!
      render json: { ok: true }
    end

    def destroy = decline

    private
      def find_request
        current_user.received_follow_requests.includes(:requester).find(params[:id])
      end
  end
end
