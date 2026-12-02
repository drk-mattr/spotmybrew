module V1
  class FeedController < ApplicationController
    # scope=city es público (la portada lo muestra); scope=friends necesita sesión y solo trae
    # amigos (follow mutuo: yo los sigo y ellos me siguen) más mis propios check-ins.
    allow_public_access only: :index
    public_rate_limit to: 300, only: :index

    # Feed "Cerca": kilómetros (default 50; se ajusta a 1..200).
    NEARBY_RADIUS_KM = 1..200
    NEARBY_DEFAULT_KM = 50

    # GET /v1/feed?scope=friends|nearby|city&lat=&lng=&radius_km=50&city=tijuana&before=<id>
    # nearby con lat/lng: check-ins de lugares a menos de radius_km, de cualquier ciudad. nearby sin lat/lng
    # y city: los de la ciudad (default Tijuana). Fuera de friends la respuesta trae `area_name`.
    def index
      return require_authentication if params[:scope] == "friends" && current_user.nil?

      scope = Checkin.visible_to(current_user).with_includes
      if params[:scope] == "friends"
        friends = scope.where(user_id: User.friends_of(current_user).select(:id))
        return render_checkins_page(friends.or(scope.where(user_id: current_user.id)))
      end

      lat, lng = coords
      if params[:scope] == "nearby" && lat
        radius = radius_km_param(NEARBY_DEFAULT_KM, NEARBY_RADIUS_KM) * 1000
        cafes = Cafe.where(checkins_count: 1..).select(:id, :lat, :lng, :city_name).within(lat, lng, radius).map(&:first)
        area = Cafe.area_name(cafes, lat: lat, lng: lng)
        scope = scope.where(cafe_id: cafes.map(&:id))
      else
        city = params.fetch(:city, Rails.configuration.x.default_city)
        area = Cafe.in_city(city).where.not(city_name: nil).pick(:city_name)
        scope = scope.joins(:cafe).merge(Cafe.in_city(city))
      end

      render_checkins_page(scope, area_name: area)
    end
  end
end
