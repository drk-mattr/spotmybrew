module V1
  class BlocksController < ApplicationController
    rate_limit to: 30, within: 1.minute, by: -> { Current.user&.id || request.remote_ip },
      with: -> { render json: { error: "Vas muy rápido. Espera un minuto." }, status: :too_many_requests }

    # POST /v1/users/:user_username/block — también deja de seguirse en los dos sentidos.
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
