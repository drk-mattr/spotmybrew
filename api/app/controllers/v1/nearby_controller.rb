module V1
  # Avisos de lugares cerca (v9, con sesión). La ubicación solo se usa para armar la respuesta:
  # no se guarda y no sale en los logs (lat/lng están en filter_parameters).
  class NearbyController < ApplicationController
    rate_limit to: 30, within: 1.minute, by: -> { Current.user&.id || request.remote_ip },
      with: -> { render json: { error: I18n.t("api.too_many_requests") }, status: :too_many_requests }

    # GET /v1/nearby/watchlist?lat=&lng= → { refresh_radius_m, places: [{ cafe, reason, friend, friend_checkin_at, radius_m }] }
    def watchlist
      lat, lng = coords
      return render(json: { error: I18n.t("api.lat_lng_required") }, status: :unprocessable_entity) unless lat

      render json: NearbyWatchlist.new(current_user, lat: lat, lng: lng).as_json
    end
  end
end
