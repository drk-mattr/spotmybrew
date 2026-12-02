module V1
  class CafesController < ApplicationController
    PUBLIC_ACTIONS = %i[show top checkins map].freeze
    MAP_LIMIT = 1000

    allow_public_access only: PUBLIC_ACTIONS
    public_rate_limit to: 120, only: :map
    public_rate_limit to: 300, only: %i[show top checkins]

    # GET /v1/cafes/:id?lat=&lng=
    def show
      lat, lng = coords
      cafe = Cafe.find(params[:id])
      render json: ApiJson.cafe(cafe, lat: lat, lng: lng, rank: cafe.rank, photo: cafe.latest_photo)
    end

    # GET /v1/cafes/top?city=tijuana&kind=coffee|beer&lat=&lng=
    # El ranking es por tipo; sin kind regresa café (lo que esperan las apps anteriores).
    def top
      lat, lng = coords
      cafes = Cafe.in_city(city).of_kind(kind_param || Cafe::DEFAULT_KIND).ranked.limit(50).to_a
      photos = Cafe.latest_photos(cafes.map(&:id))
      items = cafes.each_with_index.map { |cafe, i| ApiJson.cafe(cafe, lat: lat, lng: lng, rank: i + 1, photo: photos[cafe.id]) }
      render json: { items: items }
    end

    # GET /v1/cafes/map?city=tijuana&kind=coffee|beer — los lugares calificados de la ciudad, en orden de score.
    # Sin kind regresa los dos tipos; rank siempre es la posición dentro de su tipo.
    def map
      cafes = Cafe.in_city(city).of_kind(kind_param).ranked.where(checkins_count: 1..)
        .select(:id, :kind, :name, :address, :lat, :lng, :rating_avg, :checkins_count, :score).limit(MAP_LIMIT).to_a
      photos = Cafe.latest_photos(cafes.map(&:id))
      ranks = Cafe.ranks_by_kind(cafes)
      items = cafes.map { |cafe| ApiJson.map_cafe(cafe, rank: ranks[cafe.id], photo: photos[cafe.id]) }
      render json: { items: items }
    end

    # GET /v1/cafes/:id/checkins?before=<id>
    def checkins
      cafe = Cafe.find(params[:id])
      render json: ApiJson.page(paginate(cafe.checkins.visible_to(current_user).with_includes)) { ApiJson.checkin(_1) }
    end

    # Qué tan lejos de ti puede quedar un lugar que das de alta a mano.
    MAX_ADD_DISTANCE_M = 300

    # POST /v1/cafes { cafe: { name, lat, lng, address, kind }, user_lat, user_lng }
    # Para lugares que Google no tiene. kind default coffee. Hay que estar ahí: user_lat/user_lng (tu ubicación
    # actual) son obligatorios y el lugar no puede quedar a más de MAX_ADD_DISTANCE_M de ti.
    def create
      attrs = params.require(:cafe).permit(:name, :lat, :lng, :address, :kind).with_defaults(kind: Cafe::DEFAULT_KIND)
      user_lat = Float(params[:user_lat], exception: false)
      user_lng = Float(params[:user_lng], exception: false)
      unless user_lat&.between?(-90, 90) && user_lng&.between?(-180, 180)
        return render json: { error: "Necesitamos tu ubicación para dar de alta un lugar" }, status: :unprocessable_entity
      end
      lat = Float(attrs[:lat], exception: false)
      lng = Float(attrs[:lng], exception: false)
      if lat && lng && Geo.distance_m(user_lat, user_lng, lat, lng) > MAX_ADD_DISTANCE_M
        return render json: { error: "El lugar tiene que estar a menos de #{MAX_ADD_DISTANCE_M} m de ti. Ve al lugar para darlo de alta." }, status: :unprocessable_entity
      end

      cafe = Cafe.create!(attrs.merge(city: Rails.configuration.x.default_city, created_by: current_user))
      render json: ApiJson.cafe(cafe), status: :created
    end

    private
      def city
        params.fetch(:city, Rails.configuration.x.default_city)
      end
  end
end
