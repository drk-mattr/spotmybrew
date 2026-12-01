module V1
  class FeedController < ApplicationController
    # scope=city es público (la portada lo muestra); scope=friends necesita sesión.
    allow_public_access only: :index
    public_rate_limit to: 300, only: :index

    # GET /v1/feed?scope=friends|city&city=tijuana&before=<id>
    def index
      return require_authentication if params[:scope] == "friends" && current_user.nil?

      scope = Checkin.with_includes

      scope =
        if params[:scope] == "friends"
          scope.where(user_id: current_user.active_follows.select(:followed_id)).or(scope.where(user_id: current_user.id))
        else
          scope.joins(:cafe).where(cafes: { city: params.fetch(:city, Rails.configuration.x.default_city).downcase })
        end

      render json: ApiJson.page(paginate(scope)) { ApiJson.checkin(_1) }
    end
  end
end
