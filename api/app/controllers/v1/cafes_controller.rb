module V1
  class CafesController < ApplicationController
    PUBLIC_ACTIONS = %i[show top checkins map].freeze
    MAP_LIMIT = 1000
    # Búsqueda por radio en el mapa: metros permitidos (fuera de rango se ajusta al límite) y máximo de lugares.
    MAP_RADIUS_M = 100..20_000
    MAP_RADIUS_LIMIT = 500
    # Top cerca de ti: kilómetros (default 25; se ajusta a 1..100) y máximo de lugares.
    TOP_RADIUS_KM = 1..100
    TOP_DEFAULT_KM = 25
    TOP_LIMIT = 50

    allow_public_access only: PUBLIC_ACTIONS
    public_rate_limit to: 120, only: :map
    public_rate_limit to: 300, only: %i[show top checkins]
    rate_limit to: 30, within: 1.hour, only: :from_place, name: "from-place", by: -> { Current.user&.id || request.remote_ip },
      with: -> { render json: { error: "Agregaste muchos lugares. Intenta más tarde." }, status: :too_many_requests }
    rate_limit to: 10, within: 1.hour, only: :claim, name: "claim", by: -> { Current.user&.id || request.remote_ip },
      with: -> { render json: { error: "Demasiadas solicitudes. Intenta más tarde." }, status: :too_many_requests }

    # GET /v1/cafes/:id?lat=&lng=
    def show
      lat, lng = coords
      cafe = Cafe.find(params[:id])
      render json: ApiJson.cafe(cafe, lat: lat, lng: lng, rank: cafe.rank, photo: cafe.latest_photo)
    end

    # GET /v1/cafes/top?kind=coffee|beer&lat=&lng=&radius_km=25   (o ?city=tijuana)
    # El ranking es por tipo; sin kind regresa café (lo que esperan las apps anteriores).
    # Con lat/lng (y sin city): los lugares calificados a menos de radius_km (default 25, máx 100) de
    # cualquier ciudad, por score; rank = posición en esa lista. Sin lat/lng: la ciudad (default Tijuana).
    # `area_name`: el city_name más común entre los resultados (o el del lugar más cercano).
    def top
      lat, lng = coords
      kind = kind_param || Cafe::DEFAULT_KIND
      cafes =
        if lat && !params.key?(:city)
          radius = radius_km_param(TOP_DEFAULT_KM, TOP_RADIUS_KM) * 1000
          Cafe.of_kind(kind).ranked.near(lat, lng, radius).to_a
            .select { _1.distance_to(lat, lng) <= radius }.first(TOP_LIMIT)
        else
          Cafe.in_city(city).of_kind(kind).ranked.limit(TOP_LIMIT).to_a
        end
      photos = Cafe.latest_photos(cafes.map(&:id))
      items = cafes.each_with_index.map { |cafe, i| ApiJson.cafe(cafe, lat: lat, lng: lng, rank: i + 1, photo: photos[cafe.id]) }
      area =
        if cafes.any? || lat
          Cafe.area_name(cafes, lat: lat, lng: lng)
        else
          Cafe.in_city(city).where.not(city_name: nil).pick(:city_name)
        end
      render json: { items: items, area_name: area }
    end

    # GET /v1/cafes/map?city=tijuana&kind=coffee|beer — los lugares calificados de la ciudad, en orden de score.
    # Sin kind regresa los dos tipos; rank siempre es la posición dentro de su tipo.
    #
    # Con lat, lng y radius_m: todos los lugares de la base dentro del radio (con o sin calificaciones, de
    # cualquier ciudad), más cercano primero, con distance_m. Respuesta: { items, center, radius_m }.
    def map
      return map_radius if params.key?(:radius_m)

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
      render_checkins_page(cafe.checkins.visible_to(current_user).with_includes)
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

      # La ciudad sale del lugar de Google más cercano que ya tengamos (≤ 30 km); si no hay, "otra".
      cafe = Cafe.create!(attrs.merge(Cafe.location_for(lat, lng)).merge(created_by: current_user))
      render json: ApiJson.cafe(cafe), status: :created
    end

    # POST /v1/cafes/from_place { place_id } — agrega un lugar desde Google (o regresa el que ya tenemos).
    # No pide ubicación: Google ya confirma que existe. 201 nuevo, 200 existente.
    def from_place
      place_id = params.require(:place_id).to_s
      if (existing = Cafe.find_by(google_place_id: place_id))
        return render(json: ApiJson.cafe(existing, rank: existing.rank, photo: existing.latest_photo))
      end

      cafe = Cafe.from_place!(place_id, creator: current_user, strict_kind: true)
      render json: ApiJson.cafe(cafe, rank: cafe.rank, photo: cafe.latest_photo), status: cafe.previously_new_record? ? :created : :ok
    rescue Cafe::NotABrewPlace
      render json: { error: "Ese lugar no es cafetería ni cervecería" }, status: :unprocessable_entity
    rescue PlacesClient::Error
      render json: { error: "No pudimos encontrar ese lugar. Intenta de nuevo." }, status: :bad_gateway
    end

    # PATCH /v1/cafes/:id { name, address, description, website, instagram, phone } — dueño aprobado o admin.
    def update
      cafe = Cafe.find(params[:id])
      unless cafe.editable_by?(current_user)
        return render json: { error: "Solo el dueño puede editar este lugar" }, status: :forbidden
      end

      attrs = params.permit(:name, :address, :description, :website, :instagram, :phone)
      Cafe.transaction do
        cafe.update!(attrs)
        if cafe.owner_id != current_user.id
          AdminAction.log!(current_user, "update_cafe", cafe, changes: cafe.saved_changes.except("updated_at").transform_values { _1.map(&:to_s) })
        end
      end
      render json: ApiJson.cafe(cafe, rank: cafe.rank, photo: cafe.latest_photo)
    end

    # POST /v1/cafes/:id/claim { role: dueño|gerente|empleado, contact_phone, message } → 201 claim.
    # 422 si el lugar ya tiene dueño o ya tienes una solicitud pendiente. Avisa a REPORTS_EMAIL.
    def claim
      cafe = Cafe.find(params[:id])
      claim = cafe.claims.create!(user: current_user, role: params[:role].to_s,
        contact_phone: params[:contact_phone].to_s, message: params[:message].to_s)
      render json: ApiJson.claim(claim), status: :created
    rescue ActiveRecord::RecordNotUnique
      render json: { error: "Ya tienes una solicitud en revisión para este lugar" }, status: :unprocessable_entity
    end

    private
      # Cuadro (bounding box) en SQL y luego la distancia exacta en Ruby; sin PostGIS.
      def map_radius
        lat, lng = coords
        radius = Float(params[:radius_m].to_s, exception: false)
        radius = nil unless radius&.finite?
        unless lat && radius
          return render json: { error: "lat, lng y radius_m (metros) son obligatorios" }, status: :unprocessable_entity
        end
        radius = radius.round.clamp(MAP_RADIUS_M)

        candidates = Cafe.of_kind(kind_param).near(lat, lng, radius)
          .select(:id, :kind, :city, :name, :address, :lat, :lng, :rating_avg, :checkins_count, :score).to_a
        nearby = candidates.filter_map do |cafe|
          distance = cafe.distance_to(lat, lng)
          [ cafe, distance ] if distance <= radius
        end
        nearby = nearby.sort_by { |cafe, distance| [ distance, cafe.id ] }.first(MAP_RADIUS_LIMIT)

        cafes = nearby.map(&:first)
        photos = Cafe.latest_photos(cafes.map(&:id))
        ranks = Cafe.ranks_for(cafes)
        items = nearby.map do |cafe, distance|
          ApiJson.map_cafe(cafe, rank: ranks[cafe.id], photo: photos[cafe.id]).merge(distance_m: distance)
        end
        render json: { items: items, center: { lat: lat, lng: lng }, radius_m: radius }
      end

      def city
        params.fetch(:city, Rails.configuration.x.default_city)
      end
  end
end
