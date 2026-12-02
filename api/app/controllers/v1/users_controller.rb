module V1
  class UsersController < ApplicationController
    allow_public_access only: %i[show checkins]
    public_rate_limit to: 300, only: %i[show checkins]

    # GET /v1/users/:username
    def show
      render json: ApiJson.user(find_user, viewer: current_user)
    end

    # GET /v1/users/:username/checkins?before=<id>
    def checkins
      render json: ApiJson.page(paginate(find_user.checkins.visible_to(current_user).with_includes)) { ApiJson.checkin(_1) }
    end

    private
      def find_user
        User.find_by!(username: params[:username].to_s.downcase.delete_prefix("@"))
      end
  end
end
