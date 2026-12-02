module V1
  class FollowersController < ApplicationController
    # DELETE /v1/users/:user_username/follower — quita a esa persona de mis seguidores. Idempotente.
    def destroy
      follower = User.find_by!(username: params[:user_username].to_s.downcase.delete_prefix("@"))
      current_user.passive_follows.where(follower: follower).destroy_all
      head :no_content
    end
  end
end
