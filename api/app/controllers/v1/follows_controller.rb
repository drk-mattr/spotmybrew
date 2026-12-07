module V1
  class FollowsController < ApplicationController
    # POST /v1/users/:user_username/follow → el user json + `status`. A una cuenta privada que no sigues crea una
    # solicitud (`status: "requested"`, idempotente); si no, la sigues (`status: "following"`).
    def create
      if target.private? && target.id != current_user.id && !current_user.following?(target)
        current_user.sent_follow_requests.find_or_create_by!(target: target)
      else
        current_user.active_follows.find_or_create_by!(followed: target)
      end
      render_user(status: :created)
    rescue ActiveRecord::RecordNotUnique
      render_user(status: :created) # Otro request ganó la carrera: ya está.
    end

    # DELETE /v1/users/:user_username/follow — deja de seguir y cancela la solicitud pendiente si la hay.
    def destroy
      current_user.active_follows.where(followed: target).destroy_all
      current_user.sent_follow_requests.where(target: target).destroy_all
      render_user
    end

    private
      def target
        @target ||= User.find_by!(username: params[:user_username].to_s.downcase.delete_prefix("@"))
      end

      def render_user(status: :ok)
        json = ApiJson.user(target.reload, viewer: current_user)
        render json: json.merge(status: json[:follow_status] || "none"), status: status
      end
  end
end
