require "test_helper"

# §8 Global: cualquier ciudad. Ejemplo: una amiga en Phoenix.
class GlobalTest < ActionDispatch::IntegrationTest
  PHX = { lat: 33.4484, lng: -112.0740 }.freeze
  SEARCH_URL = "https://places.googleapis.com/v1/places:searchText".freeze
  NEARBY_URL = "https://places.googleapis.com/v1/places:searchNearby".freeze

  setup do
    ENV["GOOGLE_PLACES_API_KEY"] = "test"
    @rafa = create_user
    @headers = sign_in(@rafa)
  end

  teardown { ENV.delete("GOOGLE_PLACES_API_KEY") }

  def json_response(name)
    { status: 200, body: places_fixture(name), headers: { "Content-Type" => "application/json" } }
  end

  test "from_place guarda city, city_name y country_code de Google y van en el JSON" do
    stub_request(:get, "https://places.googleapis.com/v1/places/place_cartel")
      .with(headers: { "X-Goog-FieldMask" => /addressComponents/ })
      .to_return(json_response("details_phoenix"))

    post "/v1/cafes/from_place", params: { place_id: "place_cartel" }, headers: @headers
    assert_response :created
    body = response.parsed_body
    assert_equal [ "phoenix", "Phoenix", "US" ], body.values_at("city", "city_name", "country_code")
    assert_equal "coffee", body["kind"]
  end

  test "from_place sin datos de ciudad usa la del lugar más cercano (≤ 30 km) o otra" do
    stub_request(:get, "https://places.googleapis.com/v1/places/place_sin_ciudad").to_return(json_response("details_sin_ciudad"))
    post "/v1/cafes/from_place", params: { place_id: "place_sin_ciudad" }, headers: @headers
    assert_equal "otra", response.parsed_body["city"]

    Cafe.find_by!(google_place_id: "place_sin_ciudad").destroy!
    Cafe.create!(name: "Cartel", google_place_id: "p_cartel", **PHX, city: "phoenix", city_name: "Phoenix", country_code: "US")
    post "/v1/cafes/from_place", params: { place_id: "place_sin_ciudad" }, headers: @headers
    assert_equal [ "phoenix", "Phoenix", "US" ], response.parsed_body.values_at("city", "city_name", "country_code")
  end

  test "alta manual toma la ciudad del lugar de Google más cercano; sin ninguno, otra" do
    post "/v1/cafes", params: { cafe: { name: "Carrito", **PHX }, user_lat: PHX[:lat], user_lng: PHX[:lng] }, headers: @headers
    assert_response :created
    assert_equal "otra", response.parsed_body["city"]
    assert_nil response.parsed_body["city_name"]

    Cafe.create!(name: "Cartel", google_place_id: "p_cartel", lat: 33.46, lng: -112.07, city: "phoenix", city_name: "Phoenix", country_code: "US")
    post "/v1/cafes", params: { cafe: { name: "Carrito 2", **PHX }, user_lat: PHX[:lat], user_lng: PHX[:lng] }, headers: @headers
    assert_equal [ "phoenix", "Phoenix", "US" ], response.parsed_body.values_at("city", "city_name", "country_code")
  end

  test "places/search sin lat/lng es global (sin locationBias); con lat/lng se sesga y cachea aparte" do
    global = stub_request(:post, SEARCH_URL)
      .with(headers: { "X-Goog-FieldMask" => /places\.addressComponents/ }) { !JSON.parse(_1.body).key?("locationBias") }
      .to_return(json_response("search_phoenix"))
    biased = stub_request(:post, SEARCH_URL)
      .with { JSON.parse(_1.body).dig("locationBias", "circle", "center") == { "latitude" => 33.4484, "longitude" => -112.074 } }
      .to_return(json_response("search_phoenix"))

    get "/v1/places/search", params: { q: "cartel coffee" }
    assert_response :ok
    google = response.parsed_body["items"].find { _1["source_item"] == "google" }
    assert_equal "place_cartel", google["place_id"]
    assert_requested global, times: 1

    get "/v1/places/search", params: { q: "cartel coffee", **PHX }
    assert_equal 0, response.parsed_body["items"].first["distance_m"]
    get "/v1/places/search", params: { q: "cartel coffee", lat: 33.4481, lng: -112.0738 }
    assert_requested biased, times: 1
    assert_requested global, times: 1
  end

  test "places/nearby usa la ubicación del usuario" do
    stub = stub_request(:post, NEARBY_URL)
      .with { JSON.parse(_1.body).dig("locationRestriction", "circle", "center") == { "latitude" => 33.4484, "longitude" => -112.074 } }
      .to_return(json_response("search_phoenix"))
    get "/v1/places/nearby", params: PHX, headers: @headers
    assert_equal [ "place_cartel" ], response.parsed_body["items"].map { _1["place_id"] }
    assert_requested stub, times: 1
  end
end
