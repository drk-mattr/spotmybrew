module V1
  class PlacesController < ApplicationController
    # GET /v1/places/nearby?lat=&lng=&kind=coffee|beer
    def nearby
      lat, lng = coords
      return render(json: { error: "lat y lng son obligatorios" }, status: :bad_request) unless lat

      places = PlacesClient.new.nearby(lat: lat, lng: lng, kind: kind_param)
      render json: { items: merge_with_cafes(places, lat, lng), source: "google" }
    rescue PlacesClient::Error => e
      Rails.logger.warn("[places] nearby falló: #{e.message}")
      render json: { items: fallback(lat, lng), source: "local" }
    end

    # GET /v1/places/search?q=&lat=&lng=&kind=coffee|beer
    def search
      query = params.require(:q).to_s.strip
      lat, lng = coords
      return render(json: { items: [] }) if query.length < 2

      places = PlacesClient.new.search(query: query, lat: lat, lng: lng, kind: kind_param)
      render json: { items: merge_with_cafes(places, lat, lng), source: "google" }
    rescue PlacesClient::Error => e
      Rails.logger.warn("[places] search falló: #{e.message}")
      cafes = Cafe.of_kind(kind_param).where("name ILIKE ?", "%#{Cafe.sanitize_sql_like(query)}%").limit(20)
      render json: { items: cafes.map { ApiJson.cafe(_1, lat: lat, lng: lng) }, source: "local" }
    end

    private
      # Pega a cada resultado de Google el promedio y conteo de nuestra base,
      # y agrega las cafeterías dadas de alta a mano que estén cerca.
      def merge_with_cafes(places, lat, lng)
        known = Cafe.where(google_place_id: places.map { _1[:place_id] }).index_by(&:google_place_id)
        items = places.map { ApiJson.place(_1, cafe: known[_1[:place_id]], lat: lat, lng: lng) }

        manual = lat ? Cafe.of_kind(kind_param).where(google_place_id: nil).near(lat, lng).map { ApiJson.cafe(_1, lat: lat, lng: lng) } : []
        (items + manual).sort_by { _1[:distance_m] || Float::INFINITY }
      end

      def fallback(lat, lng)
        Cafe.of_kind(kind_param).near(lat, lng).map { ApiJson.cafe(_1, lat: lat, lng: lng) }.sort_by { _1[:distance_m] }
      end
  end
end
