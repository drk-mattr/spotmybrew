require "test_helper"

class PlacesSearchTest < ActionDispatch::IntegrationTest
  SEARCH_URL = "https://places.googleapis.com/v1/places:searchText".freeze

  setup do
    ENV["GOOGLE_PLACES_API_KEY"] = "test"
    @rafa = create_user
    # Ya lo tenemos y coincide con el place_tostador de Google.
    @tostador = create_cafe
    # Nuestro, sin Google, coincide por nombre ("cafe" sin acento).
    @mesa_local = Cafe.create!(name: "Café Mesa Local", lat: 32.52, lng: -117.03, city: "tijuana")
    Checkin.create!(user: @rafa, cafe: @tostador, rating: 5)
  end

  teardown { ENV.delete("GOOGLE_PLACES_API_KEY") }

  def stub_google(status: 200)
    stub_request(:post, SEARCH_URL).to_return(status: status, body: places_fixture("nearby"), headers: { "Content-Type" => "application/json" })
  end

  test "público: primero los nuestros, luego los de Google que no tenemos, sin duplicados" do
    stub = stub_google
    get "/v1/places/search", params: { q: "cafe", lat: 32.5149, lng: -117.0382 }
    assert_response :ok
    body = response.parsed_body
    assert_equal "google", body["source"]
    items = body["items"]
    assert_equal %w[spotmybrew spotmybrew google google], items.map { _1["source_item"] }
    assert_equal [ @mesa_local.id, @tostador.id ], items.first(2).map { _1["id"] }
    assert_equal 1, items[1]["rank"]
    assert_equal 5.0, items[1]["rating_avg"]
    assert_equal %w[place_lamesa place_insurgente], items.last(2).map { _1["place_id"] }
    assert_equal [ nil, nil ], items.last(2).map { _1["id"] }
    assert_equal "beer", items.last["kind"]
    assert items.last["distance_m"].positive?
    refute items.first.key?("favorited"), "sin sesión no hay favorited"
    assert_requested stub, times: 1
  end

  test "con sesión los nuestros traen favorited" do
    stub_google
    Favorite.create!(user: @rafa, favoritable: @tostador)
    get "/v1/places/search", params: { q: "tostador" }, headers: sign_in(@rafa)
    ours = response.parsed_body["items"].select { _1["source_item"] == "spotmybrew" }
    assert_equal [ [ @tostador.id, true ] ], ours.map { [ _1["id"], _1["favorited"] ] }
    refute response.parsed_body["items"].find { _1["source_item"] == "google" }.key?("favorited")
  end

  test "la caché de 24 h evita volver a llamar a Google" do
    stub = stub_google
    get "/v1/places/search", params: { q: "Café", lat: 32.5149, lng: -117.0382 }
    get "/v1/places/search", params: { q: " cafe ", lat: 32.5141, lng: -117.0379 }
    assert_equal "google", response.parsed_body["source"]
    assert_requested stub, times: 1

    travel 25.hours do
      get "/v1/places/search", params: { q: "cafe", lat: 32.5149, lng: -117.0382 }
    end
    assert_requested stub, times: 2
  end

  test "q corta o Google caído: solo los nuestros" do
    stub = stub_google
    get "/v1/places/search", params: { q: "ca" }
    assert_equal "local", response.parsed_body["source"]
    assert_equal [ @mesa_local.id ], response.parsed_body["items"].map { _1["id"] }
    assert_not_requested stub

    stub_google(status: 500)
    get "/v1/places/search", params: { q: "mesa" }
    assert_response :ok
    assert_equal "local", response.parsed_body["source"]
    assert_equal [ "spotmybrew" ], response.parsed_body["items"].map { _1["source_item"] }
  end

  test "rate limit: 20/min por IP sin sesión y 60/min con sesión" do
    stub_google
    20.times { get "/v1/places/search", params: { q: "ca" } }
    assert_response :ok
    get "/v1/places/search", params: { q: "ca" }
    assert_response :too_many_requests

    headers = sign_in(@rafa)
    60.times { get "/v1/places/search", params: { q: "ca" }, headers: headers }
    assert_response :ok
    get "/v1/places/search", params: { q: "ca" }, headers: headers
    assert_response :too_many_requests
  end

  # Agregar desde Google

  test "from_place pide sesión" do
    post "/v1/cafes/from_place", params: { place_id: "place_norte_tap" }, as: :json
    assert_response :unauthorized
  end

  test "from_place crea el lugar sin pedir ubicación y es idempotente" do
    stub = stub_request(:get, "https://places.googleapis.com/v1/places/place_norte_tap")
      .to_return(status: 200, body: places_fixture("details_beer"), headers: { "Content-Type" => "application/json" })
    headers = sign_in(@rafa)

    post "/v1/cafes/from_place", params: { place_id: "place_norte_tap" }, headers: headers, as: :json
    assert_response :created
    body = response.parsed_body
    assert_equal "Taproom del Norte", body["name"]
    assert_equal "beer", body["kind"]
    assert_equal "place_norte_tap", body["place_id"]
    assert_equal false, body["favorited"]
    assert_equal @rafa, Cafe.find(body["id"]).created_by

    post "/v1/cafes/from_place", params: { place_id: "place_norte_tap" }, headers: headers, as: :json
    assert_response :ok
    assert_equal body["id"], response.parsed_body["id"]
    assert_requested stub, times: 1

    post "/v1/cafes/from_place", params: { place_id: "place_tostador" }, headers: headers, as: :json
    assert_response :ok
    assert_equal @tostador.id, response.parsed_body["id"]
  end

  test "from_place: 422 si Google dice que no es café ni cerveza; 502 si Google falla" do
    restaurant = { id: "place_tacos", displayName: { text: "Tacos" }, formattedAddress: "x",
                   location: { latitude: 32.5, longitude: -117.0 }, primaryType: "restaurant", types: %w[restaurant food] }
    stub_request(:get, "https://places.googleapis.com/v1/places/place_tacos")
      .to_return(status: 200, body: restaurant.to_json, headers: { "Content-Type" => "application/json" })
    stub_request(:get, "https://places.googleapis.com/v1/places/place_caido").to_return(status: 500)
    headers = sign_in(@rafa)

    post "/v1/cafes/from_place", params: { place_id: "place_tacos" }, headers: headers, as: :json
    assert_response :unprocessable_entity
    assert_equal "Ese lugar no es cafetería ni cervecería", response.parsed_body["error"]
    refute Cafe.exists?(google_place_id: "place_tacos")

    post "/v1/cafes/from_place", params: { place_id: "place_caido" }, headers: headers, as: :json
    assert_response :bad_gateway
  end

  test "from_place: 30 por hora por usuario" do
    headers = sign_in(@rafa)
    30.times { post "/v1/cafes/from_place", params: { place_id: "place_tostador" }, headers: headers, as: :json }
    assert_response :ok
    post "/v1/cafes/from_place", params: { place_id: "place_tostador" }, headers: headers, as: :json
    assert_response :too_many_requests
  end
end
