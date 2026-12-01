module V1
  class CafesController < ApplicationController
    # GET /v1/cafes/:id?lat=&lng=
    def show
      lat, lng = coords
      cafe = Cafe.find(params[:id])
      render json: ApiJson.cafe(cafe, lat: lat, lng: lng, rank: cafe.rank, photo: cafe.latest_photo)
    end

    # GET /v1/cafes/top?city=tijuana&lat=&lng=
    def top
      lat, lng = coords
      cafes = Cafe.in_city(params.fetch(:city, Rails.configuration.x.default_city)).ranked.limit(50).to_a
      photos = Cafe.latest_photos(cafes.map(&:id))
      items = cafes.each_with_index.map { |cafe, i| ApiJson.cafe(cafe, lat: lat, lng: lng, rank: i + 1, photo: photos[cafe.id]) }
      render json: { items: items }
    end

    # GET /v1/cafes/:id/checkins?before=<id>
    def checkins
      cafe = Cafe.find(params[:id])
      render json: ApiJson.page(paginate(cafe.checkins.with_includes)) { ApiJson.checkin(_1) }
    end

    # POST /v1/cafes { name, lat, lng, address } — para cafeterías que Google no tiene.
    def create
      attrs = params.require(:cafe).permit(:name, :lat, :lng, :address)
      cafe = Cafe.create!(attrs.merge(city: Rails.configuration.x.default_city, created_by: current_user))
      render json: ApiJson.cafe(cafe), status: :created
    end
  end
end
