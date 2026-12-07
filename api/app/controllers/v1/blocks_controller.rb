module V1
  class BlocksController < ApplicationController
    PAGE_SIZE = 30

    rate_limit to: 30, within: 1.minute, only: %i[create destroy], by: -> { Current.user&.id || request.remote_ip },
      with: -> { render json: { error: I18n.t("api.too_fast") }, status: :too_many_requests }
    rate_limit to: 120, within: 1.minute, only: :index, by: -> { Current.user&.id || request.remote_ip },
      with: -> { render json: { error: I18n.t("api.too_many_requests") }, status: :too_many_requests }

    # GET /v1/me/blocks?before=<block_id> (v10) → { items: [{ user, blocked_at }], next_before }: a quién
    # bloqueaste, más recientes primero, de 30 en 30. Sin cuentas suspendidas.
    def index
      scope = current_user.active_blocks.where(blocked_id: User.not_banned.select(:id))
      scope = scope.where(id: ...params[:before].to_i) if params[:before].present?
      blocks = scope.includes(blocked: { avatar_attachment: :blob }).order(id: :desc).limit(PAGE_SIZE).to_a
      users = ApiJson.users(blocks.map(&:blocked), viewer: current_user)
      render json: {
        items: blocks.zip(users).map { |block, user| { user: user, blocked_at: block.created_at.iso8601 } },
        next_before: blocks.size == PAGE_SIZE ? blocks.last.id : nil
      }
    end

    # POST /v1/users/:user_username/block — también deja de seguirse en los dos sentidos y borra las
    # solicitudes de seguimiento pendientes entre los dos.
    def create
      current_user.active_blocks.find_or_create_by!(blocked: target)
      render json: ApiJson.user(target.reload, viewer: current_user), status: :created
    end

    # DELETE /v1/users/:user_username/block
    def destroy
      current_user.active_blocks.where(blocked: target).delete_all
      render json: ApiJson.user(target.reload, viewer: current_user)
    end

    private
      def target
        @target ||= User.find_by!(username: params[:user_username].to_s.downcase.delete_prefix("@"))
      end
  end
end
