module V1
  class MeController < ApplicationController
    # GET /v1/me
    def show
      render json: ApiJson.me(current_user)
    end

    # PATCH /v1/me { username, display_name, avatar (signed_id) }
    def update
      attrs = params.permit(:username, :display_name, :avatar)
      current_user.update!(attrs.compact_blank)
      render json: ApiJson.me(current_user)
    end
  end
end
