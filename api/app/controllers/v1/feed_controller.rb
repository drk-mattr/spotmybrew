module V1
  class FeedController < ApplicationController
    # scope=city es público (la portada lo muestra); scope=friends necesita sesión y solo trae
    # amigos (follow mutuo: yo los sigo y ellos me siguen) más mis propios check-ins.
    allow_public_access only: :index
    public_rate_limit to: 300, only: :index

    # GET /v1/feed?scope=friends|city&city=tijuana&before=<id>
    def index
      return require_authentication if params[:scope] == "friends" && current_user.nil?

      scope = Checkin.visible_to(current_user).with_includes

      scope =
        if params[:scope] == "friends"
          scope.where(user_id: User.friends_of(current_user).select(:id)).or(scope.where(user_id: current_user.id))
        else
          scope.joins(:cafe).where(cafes: { city: params.fetch(:city, Rails.configuration.x.default_city).downcase })
        end

      render json: ApiJson.page(paginate(scope)) { ApiJson.checkin(_1) }
    end
  end
end
