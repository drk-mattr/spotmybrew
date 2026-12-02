require "net/http"

# Cliente mínimo de Google Places API (New). Solo se usa desde el servidor:
# la API key nunca llega a los clientes.
class PlacesClient
  class Error < StandardError; end

  BASE_URL = "https://places.googleapis.com/v1"
  # primaryType y types están en el mismo SKU (Pro) que displayName/location: no suben el costo.
  # addressComponents (de ahí sale la ciudad) es Essentials en Place Details y Pro en Text/Nearby Search:
  # tampoco sube el costo. https://developers.google.com/maps/documentation/places/web-service/data-fields
  FIELDS = %w[id displayName formattedAddress location primaryType types addressComponents].freeze
  # De dónde sale la ciudad, en orden de preferencia.
  CITY_COMPONENTS = %w[locality administrative_area_level_2 administrative_area_level_1].freeze

  # Tipos de Places API (New), Tabla A → nuestro `kind`. Verificados en
  # https://developers.google.com/maps/documentation/places/web-service/place-types
  # Manda primaryType; si no viene, el primer tipo de `types` que reconozcamos.
  KIND_TYPES = {
    "beer" => %w[brewery brewpub beer_garden pub gastropub irish_pub bar],
    "coffee" => %w[coffee_shop coffee_roastery coffee_stand cafe]
  }.freeze
  # Text Search solo acepta un includedType: con él sesgamos la búsqueda cuando piden un tipo.
  SEARCH_TYPE = { "coffee" => "cafe", "beer" => "bar" }.freeze
  NEARBY_RADIUS_M = 1500.0
  SEARCH_RADIUS_M = 10_000.0
  CACHE_TTL = 10.minutes
  # La búsqueda por texto es lo más caro de Google: se cachea 24 h por (q normalizada, lat/lng a 2 decimales, kind).
  SEARCH_CACHE_TTL = 24.hours

  def initialize(api_key: ENV["GOOGLE_PLACES_API_KEY"])
    @api_key = api_key
  end

  # Tipo de lugar según los tipos de Google; nil si no es café ni cerveza.
  def self.kind_for(primary_type, types = [])
    [ primary_type, *types ].compact.each do |type|
      KIND_TYPES.each { |kind, list| return kind if list.include?(type) }
    end
    nil
  end

  # { city:, city_name:, country_code: } a partir de addressComponents (city es la llave normalizada).
  # Sin componentes de ciudad, city y city_name quedan nil.
  def self.city_from(components)
    components = Array(components)
    find = ->(type) { components.find { Array(_1["types"]).include?(type) } }
    place = CITY_COMPONENTS.lazy.filter_map { find.(_1) }.first
    name = place && (place["longText"].presence || place["shortText"])
    country = find.("country")&.dig("shortText").to_s.upcase.presence
    { city: Cafe.normalize_city(name).presence, city_name: name.presence, country_code: country&.first(2) }
  end

  # Una sola llamada con todos los tipos pedidos (includedTypes acepta una lista).
  def nearby(lat:, lng:, kind: nil)
    Rails.cache.fetch([ "places-nearby", lat.to_f.round(3), lng.to_f.round(3), kind ], expires_in: CACHE_TTL) do
      kinds = kind ? [ kind ] : KIND_TYPES.keys
      body = {
        includedTypes: kinds.flat_map { KIND_TYPES[_1] },
        maxResultCount: 20,
        rankPreference: "DISTANCE",
        locationRestriction: { circle: { center: { latitude: lat.to_f, longitude: lng.to_f }, radius: NEARBY_RADIUS_M } }
      }
      # includedTypes ya filtra: lo que llegue sin tipo reconocido es del tipo pedido (o café).
      results = post("/places:searchNearby", body, field_mask: places_mask).fetch("places", []).map { normalize(_1) }
      results.map { _1[:kind] ? _1 : _1.merge(kind: kind || Cafe::DEFAULT_KIND) }.then { only_kinds(_1, kind) }
    end
  end

  # Sin kind no mandamos includedType; en ambos casos descartamos lo que no sea café ni cerveza.
  # Sin lat/lng la búsqueda es global (sin locationBias).
  def search(query:, lat: nil, lng: nil, kind: nil)
    key = [ "places-search", Drink.normalize_name(query), lat&.to_f&.round(2), lng&.to_f&.round(2), kind ]
    Rails.cache.fetch(key, expires_in: SEARCH_CACHE_TTL) do
      body = { textQuery: query, pageSize: 20 }
      body[:includedType] = SEARCH_TYPE[kind] if kind
      if lat && lng
        body[:locationBias] = { circle: { center: { latitude: lat.to_f, longitude: lng.to_f }, radius: SEARCH_RADIUS_M } }
      end
      results = post("/places:searchText", body, field_mask: places_mask).fetch("places", []).map { normalize(_1) }
      only_kinds(results, kind)
    end
  end

  def details(place_id)
    raise Error, "place_id inválido" unless place_id.to_s.match?(/\A[A-Za-z0-9_-]+\z/)

    normalize(get("/places/#{place_id}", field_mask: FIELDS.join(",")))
  end

  private
    def places_mask
      FIELDS.map { "places.#{_1}" }.join(",")
    end

    # Solo lugares que reconocemos como café o cerveza (y del kind pedido, si hay).
    def only_kinds(results, kind)
      results.select { _1[:kind] && (kind.nil? || _1[:kind] == kind) }
    end

    def normalize(place)
      {
        place_id: place["id"],
        kind: self.class.kind_for(place["primaryType"], place["types"] || []),
        name: place.dig("displayName", "text"),
        address: place["formattedAddress"],
        lat: place.dig("location", "latitude"),
        lng: place.dig("location", "longitude")
      }.merge(self.class.city_from(place["addressComponents"]))
    end

    def post(path, body, field_mask:)
      request(Net::HTTP::Post.new(uri(path)), field_mask:, body: body.to_json)
    end

    def get(path, field_mask:)
      request(Net::HTTP::Get.new(uri(path)), field_mask:)
    end

    def uri(path)
      URI("#{BASE_URL}#{path}")
    end

    def request(req, field_mask:, body: nil)
      raise Error, "Falta GOOGLE_PLACES_API_KEY" if @api_key.blank?

      req["Content-Type"] = "application/json"
      req["X-Goog-Api-Key"] = @api_key
      req["X-Goog-FieldMask"] = field_mask
      req["Accept-Language"] = "es"
      req.body = body if body

      response = Net::HTTP.start(req.uri.host, req.uri.port, use_ssl: true, open_timeout: 3, read_timeout: 5) do |http|
        http.request(req)
      end

      unless response.is_a?(Net::HTTPSuccess)
        raise Error, "Google Places respondió #{response.code}"
      end

      JSON.parse(response.body)
    rescue Net::OpenTimeout, Net::ReadTimeout, SocketError, Errno::ECONNREFUSED, JSON::ParserError => e
      raise Error, e.message
    end
end
