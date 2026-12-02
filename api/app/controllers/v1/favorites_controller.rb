module V1
  # Favoritos privados de lugares y bebidas: solo los ve su dueño.
  class FavoritesController < ApplicationController
    PAGE_SIZE = 30

    rate_limit to: 60, within: 1.minute, only: %i[create destroy], by: -> { Current.user&.id || request.remote_ip },
      with: -> { render json: { error: "Vas muy rápido. Espera un minuto." }, status: :too_many_requests }

    # POST /v1/cafes/:cafe_id/favorite, /v1/drinks/:drink_id/favorite — idempotente.
    def create
      target = favoritable
      unless current_user.favorites.exists?(favoritable: target)
        begin
          current_user.favorites.create!(favoritable: target)
        rescue ActiveRecord::RecordNotUnique
          # Otro request ganó la carrera: ya está.
        end
      end
      render json: { favorited: true }
    end

    # DELETE /v1/cafes/:cafe_id/favorite, /v1/drinks/:drink_id/favorite — idempotente.
    def destroy
      current_user.favorites.where(favoritable: favoritable).delete_all
      render json: { favorited: false }
    end

    # GET /v1/me/favorites?type=cafe|drink&lat=&lng=&before=<favorite_id>
    # Sin type: { cafes: [primeros 30], drinks: [primeros 30] }.
    def index
      lat, lng = coords
      case params[:type].presence
      when "cafe"
        favorites = page("Cafe")
        render json: { items: cafe_items(favorites, lat, lng), next_before: next_before(favorites) }
      when "drink"
        favorites = page("Drink")
        render json: { items: drink_items(favorites, lat, lng), next_before: next_before(favorites) }
      when nil
        render json: { cafes: cafe_items(page("Cafe", cursor: false), lat, lng), drinks: drink_items(page("Drink", cursor: false), lat, lng) }
      else
        render json: { error: "type debe ser cafe o drink" }, status: :unprocessable_entity
      end
    end

    private
      def favoritable
        params[:cafe_id] ? Cafe.find(params[:cafe_id]) : Drink.find(params[:drink_id])
      end

      def page(type, cursor: true)
        scope = current_user.favorites.where(favoritable_type: type)
        scope = scope.where(id: ...params[:before].to_i) if cursor && params[:before].present?
        includes = type == "Drink" ? :cafe : []
        scope.includes(favoritable: includes).order(id: :desc).limit(PAGE_SIZE).to_a
      end

      def next_before(favorites)
        favorites.size == PAGE_SIZE ? favorites.last.id : nil
      end

      def cafe_items(favorites, lat, lng)
        cafes = favorites.map(&:favoritable)
        photos = Cafe.latest_photos(cafes.map(&:id))
        ranks = Cafe.ranks_for(cafes)
        favorites.map do |favorite|
          cafe = favorite.favoritable
          ApiJson.cafe(cafe, lat: lat, lng: lng, rank: ranks[cafe.id], photo: photos[cafe.id])
            .merge(favorited_at: favorite.created_at.iso8601)
        end
      end

      def drink_items(favorites, lat, lng)
        cafes = favorites.map { _1.favoritable.cafe }.uniq
        photos = Cafe.latest_photos(cafes.map(&:id))
        ranks = Cafe.ranks_for(cafes)
        favorites.map do |favorite|
          drink = favorite.favoritable
          {
            drink: ApiJson.drink(drink),
            cafe: ApiJson.cafe(drink.cafe, lat: lat, lng: lng, rank: ranks[drink.cafe_id], photo: photos[drink.cafe_id]),
            favorited_at: favorite.created_at.iso8601
          }
        end
      end
  end
end
