require "test_helper"

class KindsTest < ActionDispatch::IntegrationTest
  setup do
    @rafa = create_user
    @ana = create_user(email: "ana@example.com", username: "ana")
    @headers = sign_in(@rafa)
    @norte = create_cafe
    @sur = create_cafe(name: "Café Sur", place_id: "place_sur", lat: 32.50, lng: -117.00)
    @insurgente = Cafe.create!(name: "Cervecería Insurgente", google_place_id: "place_insurgente", lat: 32.517, lng: -117.041, city: "tijuana", kind: "beer")
    @tap = Cafe.create!(name: "Taproom Norte", lat: 32.533, lng: -117.037, city: "tijuana", kind: "beer")
    Checkin.create!(user: @rafa, cafe: @norte, rating: 5)
    Checkin.create!(user: @ana, cafe: @norte, rating: 4.5)
    Checkin.create!(user: @rafa, cafe: @sur, rating: 3)
    Checkin.create!(user: @rafa, cafe: @insurgente, rating: 4.5, drink: "IPA")
    Checkin.create!(user: @ana, cafe: @tap, rating: 3.5, drink: "Stout")
  end

  test "rank es por tipo en detalle y top" do
    get "/v1/cafes/#{@insurgente.id}"
    assert_equal "beer", response.parsed_body["kind"]
    assert_equal 1, response.parsed_body["rank"]

    get "/v1/cafes/#{@norte.id}"
    assert_equal "coffee", response.parsed_body["kind"]
    assert_equal 1, response.parsed_body["rank"]

    get "/v1/cafes/top", params: { kind: "beer" }
    items = response.parsed_body["items"]
    assert_equal [ @insurgente.id, @tap.id ], items.map { _1["id"] }
    assert_equal [ 1, 2 ], items.map { _1["rank"] }

    get "/v1/cafes/top"
    assert_equal [ @norte.id, @sur.id ], response.parsed_body["items"].map { _1["id"] }, "sin kind el top es de café"
  end

  test "mapa con los dos tipos y rank por tipo; filtro por kind" do
    get "/v1/cafes/map"
    items = response.parsed_body["items"].index_by { _1["id"] }
    assert_equal 4, items.size
    assert_equal({ "kind" => "coffee", "rank" => 1 }, items[@norte.id].slice("kind", "rank"))
    assert_equal({ "kind" => "coffee", "rank" => 2 }, items[@sur.id].slice("kind", "rank"))
    assert_equal({ "kind" => "beer", "rank" => 1 }, items[@insurgente.id].slice("kind", "rank"))
    assert_equal({ "kind" => "beer", "rank" => 2 }, items[@tap.id].slice("kind", "rank"))

    get "/v1/cafes/map", params: { kind: "beer" }
    assert_equal [ @insurgente.id, @tap.id ], response.parsed_body["items"].map { _1["id"] }

    get "/v1/cafes/map", params: { kind: "vino" }
    assert_equal 4, response.parsed_body["items"].size, "un kind desconocido se ignora"
  end

  test "alta manual acepta kind y por defecto es coffee" do
    post "/v1/cafes", params: { cafe: { name: "Bodega 664", lat: 32.52, lng: -117.03, kind: "beer" }, user_lat: 32.52, user_lng: -117.03 }, headers: @headers, as: :json
    assert_response :created
    assert_equal "beer", response.parsed_body["kind"]

    post "/v1/cafes", params: { cafe: { name: "Café Nuevo", lat: 32.52, lng: -117.03 }, user_lat: 32.5201, user_lng: -117.0301 }, headers: @headers, as: :json
    assert_equal "coffee", response.parsed_body["kind"]

    post "/v1/cafes", params: { cafe: { name: "Vinos", lat: 32.52, lng: -117.03, kind: "wine" }, user_lat: 32.52, user_lng: -117.03 }, headers: @headers, as: :json
    assert_response :unprocessable_entity
  end

  test "alta manual exige tu ubicación y que el lugar esté cerca de ti" do
    cafe = { name: "Barra Nueva", lat: 32.52, lng: -117.03 }

    assert_no_difference -> { Cafe.count } do
      post "/v1/cafes", params: { cafe: cafe }, headers: @headers, as: :json
      assert_response :unprocessable_entity
      assert_match "ubicación", response.parsed_body["error"]

      post "/v1/cafes", params: { cafe: cafe, user_lat: "abc", user_lng: -117.03 }, headers: @headers, as: :json
      assert_response :unprocessable_entity

      # ~1.1 km al norte
      post "/v1/cafes", params: { cafe: cafe, user_lat: 32.53, user_lng: -117.03 }, headers: @headers, as: :json
      assert_response :unprocessable_entity
      assert_match "300 m", response.parsed_body["error"]
    end

    # ~150 m
    post "/v1/cafes", params: { cafe: cafe, user_lat: 32.52135, user_lng: -117.03 }, headers: @headers, as: :json
    assert_response :created
  end

  test "el check-in trae el kind del lugar" do
    get "/v1/users/ana/checkins"
    assert_equal %w[beer coffee], response.parsed_body["items"].map { _1.dig("cafe", "kind") }
  end

  test "nearby pide café y cerveza en una sola llamada y marca el kind" do
    with_places_key do
      stub = stub_request(:post, "https://places.googleapis.com/v1/places:searchNearby")
        .with { |req| JSON.parse(req.body)["includedTypes"].to_set >= %w[cafe coffee_shop brewery brewpub bar pub].to_set }
        .to_return(status: 200, body: places_fixture("nearby"), headers: { "Content-Type" => "application/json" })

      get "/v1/places/nearby", params: { lat: 32.5149, lng: -117.0382 }, headers: @headers
      assert_requested stub, times: 1
      kinds = response.parsed_body["items"].to_h { [ _1["name"], _1["kind"] ] }
      assert_equal "coffee", kinds["Tostador Norte"]
      assert_equal "beer", kinds["Cervecería Insurgente"]
    end
  end

  test "nearby con kind=beer solo pide tipos de cerveza" do
    with_places_key do
      stub_request(:post, "https://places.googleapis.com/v1/places:searchNearby")
        .with { |req| (JSON.parse(req.body)["includedTypes"] & %w[cafe coffee_shop]).empty? }
        .to_return(status: 200, body: places_fixture("nearby"), headers: { "Content-Type" => "application/json" })

      get "/v1/places/nearby", params: { lat: 32.5149, lng: -117.0382, kind: "beer" }, headers: @headers
      names = response.parsed_body["items"].map { _1["name"] }
      assert_includes names, "Cervecería Insurgente"
      assert_not_includes names, "Café La Mesa"
      assert response.parsed_body["items"].all? { _1["kind"] == "beer" }
    end
  end

  test "search sin kind descarta lo que no es café ni cerveza; con kind usa includedType" do
    body = { places: [
      { id: "p1", displayName: { text: "Café Uno" }, location: { latitude: 32.5, longitude: -117 }, primaryType: "cafe", types: %w[cafe] },
      { id: "p2", displayName: { text: "Tacos Uno" }, location: { latitude: 32.5, longitude: -117 }, primaryType: "restaurant", types: %w[restaurant] },
      { id: "p3", displayName: { text: "Cerveza Uno" }, location: { latitude: 32.5, longitude: -117 }, primaryType: "brewpub", types: %w[brewpub] }
    ] }.to_json

    with_places_key do
      any = stub_request(:post, "https://places.googleapis.com/v1/places:searchText")
        .with { |req| !JSON.parse(req.body).key?("includedType") }
        .to_return(status: 200, body: body, headers: { "Content-Type" => "application/json" })
      get "/v1/places/search", params: { q: "uno" }, headers: @headers
      assert_requested any, times: 1
      assert_equal({ "Café Uno" => "coffee", "Cerveza Uno" => "beer" }, response.parsed_body["items"].to_h { [ _1["name"], _1["kind"] ] })

      beer = stub_request(:post, "https://places.googleapis.com/v1/places:searchText")
        .with { |req| JSON.parse(req.body)["includedType"] == "bar" }
        .to_return(status: 200, body: body, headers: { "Content-Type" => "application/json" })
      get "/v1/places/search", params: { q: "uno", kind: "beer" }, headers: @headers
      assert_requested beer, times: 1
      assert_equal [ "Cerveza Uno" ], response.parsed_body["items"].map { _1["name"] }
    end
  end

  private
    def with_places_key
      ENV["GOOGLE_PLACES_API_KEY"] = "test"
      yield
    ensure
      ENV.delete("GOOGLE_PLACES_API_KEY")
    end
end
