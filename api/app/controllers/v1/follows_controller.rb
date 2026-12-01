module V1
  class FollowsController < ApplicationController
    # POST /v1/users/:user_username/follow
    def create
      current_user.active_follows.find_or_create_by!(followed: target)
      render json: ApiJson.user(target.reload, viewer: current_user), status: :created
    end

    # DELETE /v1/users/:user_username/follow
    def destroy
      current_user.active_follows.where(followed: target).destroy_all
      render json: ApiJson.user(target.reload, viewer: current_user)
    end

    private
      def target
        @target ||= User.find_by!(username: params[:user_username].to_s.downcase.delete_prefix("@"))
      end
  end
end
