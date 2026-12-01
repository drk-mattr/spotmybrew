require "net/http"

# Cliente mínimo de Google Places API (New). Solo se usa desde el servidor:
# la API key nunca llega a los clientes.
class PlacesClient
  class Error < StandardError; end

  BASE_URL = "https://places.googleapis.com/v1"
  FIELDS = %w[id displayName formattedAddress location].freeze
  CAFE_TYPES = %w[cafe coffee_shop].freeze
  NEARBY_RADIUS_M = 1500.0
  SEARCH_RADIUS_M = 10_000.0
  CACHE_TTL = 10.minutes

  def initialize(api_key: ENV["GOOGLE_PLACES_API_KEY"])
    @api_key = api_key
  end

  def nearby(lat:, lng:)
    Rails.cache.fetch([ "places-nearby", lat.to_f.round(3), lng.to_f.round(3) ], expires_in: CACHE_TTL) do
      body = {
        includedTypes: CAFE_TYPES,
        maxResultCount: 20,
        rankPreference: "DISTANCE",
        locationRestriction: { circle: { center: { latitude: lat.to_f, longitude: lng.to_f }, radius: NEARBY_RADIUS_M } }
      }
      post("/places:searchNearby", body, field_mask: places_mask).fetch("places", []).map { normalize(_1) }
    end
  end

  def search(query:, lat: nil, lng: nil)
    key = [ "places-search", query.to_s.downcase.squish, lat&.to_f&.round(2), lng&.to_f&.round(2) ]
    Rails.cache.fetch(key, expires_in: CACHE_TTL) do
      body = { textQuery: query, includedType: "cafe", pageSize: 20 }
      if lat && lng
        body[:locationBias] = { circle: { center: { latitude: lat.to_f, longitude: lng.to_f }, radius: SEARCH_RADIUS_M } }
      end
      post("/places:searchText", body, field_mask: places_mask).fetch("places", []).map { normalize(_1) }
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

    def normalize(place)
      {
        place_id: place["id"],
        name: place.dig("displayName", "text"),
        address: place["formattedAddress"],
        lat: place.dig("location", "latitude"),
        lng: place.dig("location", "longitude")
      }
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
