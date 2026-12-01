module V1
  class FeedController < ApplicationController
    # GET /v1/feed?scope=friends|city&city=tijuana&before=<id>
    def index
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
