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
      render json: ApiJson.page(paginate(cafe.checkins.with_includes)) { ApiJson.checkin(_1) }
    end

    # POST /v1/cafes { cafe: { name, lat, lng, address, kind } } — para lugares que Google no tiene. kind default coffee.
    def create
      attrs = params.require(:cafe).permit(:name, :lat, :lng, :address, :kind).with_defaults(kind: Cafe::DEFAULT_KIND)
      cafe = Cafe.create!(attrs.merge(city: Rails.configuration.x.default_city, created_by: current_user))
      render json: ApiJson.cafe(cafe), status: :created
    end

    private
      def city
        params.fetch(:city, Rails.configuration.x.default_city)
      end
  end
end
