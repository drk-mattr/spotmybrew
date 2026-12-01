module V1
  class CafesController < ApplicationController
    # GET /v1/cafes/:id
    def show
      lat, lng = coords
      render json: ApiJson.cafe(Cafe.find(params[:id]), lat: lat, lng: lng)
    end

    # GET /v1/cafes/top?city=tijuana
    def top
      lat, lng = coords
      cafes = Cafe.in_city(params.fetch(:city, Rails.configuration.x.default_city)).ranked.limit(50)
      render json: { items: cafes.map { ApiJson.cafe(_1, lat: lat, lng: lng) } }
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
