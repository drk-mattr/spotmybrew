module V1
  class PlacesController < ApplicationController
    # Con q de 3 o más caracteres se consulta Google; con menos solo nuestra base.
    GOOGLE_MIN_QUERY = 3
    LOCAL_LIMIT = 20
    LOCAL_CANDIDATES = 100

    allow_public_access only: :search
    rate_limit to: 20, within: 1.minute, only: :search, name: "search-anon", by: -> { request.remote_ip },
      if: -> { Current.user.nil? },
      with: -> { render json: { error: "Demasiadas búsquedas. Intenta en un momento." }, status: :too_many_requests }
    rate_limit to: 60, within: 1.minute, only: :search, name: "search-user", by: -> { Current.user.id },
      if: -> { Current.user },
      with: -> { render json: { error: "Demasiadas búsquedas. Intenta en un momento." }, status: :too_many_requests }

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

    # GET /v1/places/search?q=&lat=&lng=&kind=coffee|beer — público.
    # Primero los lugares de SpotMyBrew (`source_item: "spotmybrew"`), luego los de Google que no tenemos
    # (`source_item: "google"`, id null). Sin duplicados por google_place_id. Si Google falla o q es corta,
    # solo los nuestros (`source: "local"`).
    def search
      query = params.require(:q).to_s.squish
      lat, lng = coords
      return render(json: { items: [], source: "local" }) if query.empty?

      ours = local_matches(query, lat, lng)
      return render(json: { items: our_items(ours, lat, lng), source: "local" }) if query.length < GOOGLE_MIN_QUERY

      places =
        begin
          PlacesClient.new.search(query: query, lat: lat, lng: lng, kind: kind_param)
        rescue PlacesClient::Error => e
          Rails.logger.warn("[places] search falló: #{e.message}")
          return render(json: { items: our_items(ours, lat, lng), source: "local" })
        end

      known = Cafe.where(google_place_id: places.map { _1[:place_id] }).index_by(&:google_place_id)
      seen = ours.map(&:id).to_set
      ours += places.filter_map { known[_1[:place_id]] }.reject { seen.include?(_1.id) }
      google = places.reject { known.key?(_1[:place_id]) }.uniq { _1[:place_id] }

      items = our_items(ours, lat, lng) +
        google.map { ApiJson.place(_1, lat: lat, lng: lng).merge(source_item: "google") }
      render json: { items: items, source: "google" }
    end

    private
      # Nuestros lugares por nombre: el más cercano primero si hay coordenadas; si no, el más calificado.
      def local_matches(query, lat, lng)
        cafes = Cafe.of_kind(kind_param).name_matching(query)
          .order(checkins_count: :desc, id: :asc).limit(LOCAL_CANDIDATES).to_a
        cafes = cafes.sort_by { [ _1.distance_to(lat, lng), _1.id ] } if lat
        cafes.first(LOCAL_LIMIT)
      end

      def our_items(cafes, lat, lng)
        photos = Cafe.latest_photos(cafes.map(&:id))
        ranks = Cafe.ranks_for(cafes)
        cafes.map do |cafe|
          ApiJson.cafe(cafe, lat: lat, lng: lng, rank: ranks[cafe.id], photo: photos[cafe.id]).merge(source_item: "spotmybrew")
        end
      end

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
