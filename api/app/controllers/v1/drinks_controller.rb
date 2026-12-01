module V1
  # Bebidas: el menú de cada lugar y la búsqueda "¿dónde hay Honey Cinnamon Latte?".
  class DrinksController < ApplicationController
    PUBLIC_ACTIONS = %i[search suggest index].freeze
    # Candidatas que traemos antes de desempatar por distancia en Ruby.
    SEARCH_CANDIDATES = 200

    allow_public_access only: PUBLIC_ACTIONS
    public_rate_limit to: 120, only: %i[search suggest]
    public_rate_limit to: 300, only: :index
    rate_limit to: 30, within: 1.minute, only: :create,
      by: -> { Current.user&.id || request.remote_ip },
      with: -> { render json: { error: "Vas muy rápido. Espera un minuto." }, status: :too_many_requests }

    # GET /v1/drinks/search?q=&kind=coffee|beer&lat=&lng=&city=tijuana
    def search
      lat, lng = coords
      drinks = Drink.matching(params[:q]).of_category(kind_param)
        .joins(:cafe).merge(Cafe.in_city(city)).preload(:cafe)
        .order(Arel.sql("match_quality ASC, drinks.rating_avg DESC NULLS LAST, drinks.checkins_count DESC, drinks.id ASC"))
        .limit(SEARCH_CANDIDATES).to_a
      if lat && lng
        drinks = drinks.each_with_index.sort_by do |drink, i|
          [ drink.match_quality, -(drink.rating_avg || -1), -drink.checkins_count, drink.cafe.distance_to(lat, lng), i ]
        end.map(&:first)
      end
      drinks = drinks.first(Drink::SEARCH_LIMIT)

      photos = Cafe.latest_photos(drinks.map(&:cafe_id).uniq)
      items = drinks.map do |drink|
        { drink: ApiJson.drink(drink), cafe: ApiJson.cafe(drink.cafe, lat: lat, lng: lng, photo: photos[drink.cafe_id]) }
      end
      render json: { items: items }
    end

    # GET /v1/drinks/suggest?q=&kind= — nombres distintos para autocompletar, con en cuántos lugares hay.
    def suggest
      scope = params[:q].present? ? Drink.matching(params[:q]) : Drink.select("drinks.*", "0 AS match_quality")
      rows = Drink.from(scope.of_category(kind_param), :drinks)
        .group(:normalized_name)
        .order(Arel.sql("min(match_quality) ASC, count(*) DESC, sum(checkins_count) DESC, normalized_name ASC"))
        .limit(Drink::SUGGEST_LIMIT)
        .pluck(Arel.sql("(array_agg(name ORDER BY checkins_count DESC, id ASC))[1]"), Arel.sql("count(*)"))
      render json: { items: rows.map { |name, places_count| { name: name, places_count: places_count } } }
    end

    # GET /v1/cafes/:cafe_id/drinks — el menú del lugar, lo más pedido primero.
    def index
      cafe = Cafe.find(params[:cafe_id])
      render json: { items: cafe.drinks.popular.map { ApiJson.drink(_1) } }
    end

    # POST /v1/cafes/:cafe_id/drinks { name } — agrega una bebida al menú sin calificarla. Idempotente.
    def create
      cafe = Cafe.find(params[:cafe_id])
      name = params.require(:name).to_s.squish
      existing = cafe.drinks.find_by(normalized_name: Drink.normalize_name(name))
      drink = existing || Drink.find_or_add!(cafe, name, user: current_user)
      render json: ApiJson.drink(drink), status: existing ? :ok : :created
    end

    private
      def city
        params.fetch(:city, Rails.configuration.x.default_city)
      end
  end
end
