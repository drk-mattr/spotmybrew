require "test_helper"

# §8 Global: lo mejor y lo reciente cerca de ti (top y feed por radio), en cualquier ciudad.
class NearbyTest < ActionDispatch::IntegrationTest
  PHX = { lat: 33.4484, lng: -112.0740 }.freeze

  setup do
    @users = 8.times.map { |i| create_user(email: "u#{i}@example.com", username: "user#{i}") }
  end

  def rate(cafe, *ratings)
    ratings.each_with_index { |r, i| Checkin.create!(user: @users[i], cafe: cafe, rating: r) }
  end

  # Phoenix (2 lugares) y Tempe (~13 km) dentro de 25 km; Tucson (~170 km) y Tijuana fuera.
  def setup_arizona
    @cartel = Cafe.create!(name: "Cartel", google_place_id: "p_cartel", **PHX, city: "phoenix", city_name: "Phoenix", country_code: "US")
    @lux = Cafe.create!(name: "Lux", google_place_id: "p_lux", lat: 33.4950, lng: -112.0740, city: "phoenix", city_name: "Phoenix", country_code: "US")
    @tempe = Cafe.create!(name: "Tempe Coffee", google_place_id: "p_tempe", lat: 33.4255, lng: -111.9400, city: "tempe", city_name: "Tempe", country_code: "US")
    @tucson = Cafe.create!(name: "Tucson Coffee", google_place_id: "p_tucson", lat: 32.2226, lng: -110.9747, city: "tucson", city_name: "Tucson", country_code: "US")
    @tj = create_cafe
    rate(@cartel, 5, 5, 5, 5, 5, 5)
    rate(@tempe, 4.5, 4.5, 4.5, 4.5)
    rate(@lux, 3)
    rate(@tucson, 5, 5, 5, 5, 5, 5, 5, 5)
    rate(@tj, 5, 5, 5, 5, 5, 5, 5, 5)
    Rails.cache.clear
    Cafe.find_each(&:recalculate_stats!)
  end

  test "top con lat/lng: ranking dentro del radio entre ciudades, rank = posición, area_name" do
    setup_arizona
    get "/v1/cafes/top", params: PHX
    assert_response :ok
    body = response.parsed_body
    items = body["items"]
    assert_equal [ @cartel.id, @tempe.id, @lux.id ], items.map { _1["id"] }
    assert_equal [ 1, 2, 3 ], items.map { _1["rank"] }
    assert_equal items.map { _1["score"] }.sort.reverse, items.map { _1["score"] }
    assert_equal "Phoenix", body["area_name"]
    assert_equal [ "Phoenix", "US" ], items.first.values_at("city_name", "country_code")
    assert_equal 0, items.first["distance_m"]

    # radius_km se ajusta a 100 como máximo: Tucson (~170 km) sigue fuera.
    get "/v1/cafes/top", params: { **PHX, radius_km: 500 }
    assert_not_includes response.parsed_body["items"].map { _1["id"] }, @tucson.id

    # Solo Tempe en 2 km a su alrededor.
    get "/v1/cafes/top", params: { lat: 33.4255, lng: -111.9400, radius_km: 2 }
    assert_equal [ [ @tempe.id, 1 ] ], response.parsed_body["items"].map { [ _1["id"], _1["rank"] ] }
    assert_equal "Tempe", response.parsed_body["area_name"]

    # Cerveza: no hay ninguna en el radio.
    get "/v1/cafes/top", params: { **PHX, kind: "beer" }
    assert_empty response.parsed_body["items"]
    assert_equal "Phoenix", response.parsed_body["area_name"]
  end

  test "top sin resultados: area_name del lugar más cercano; sin ninguno, null" do
    get "/v1/cafes/top", params: PHX
    assert_nil response.parsed_body["area_name"]

    setup_arizona
    # Prescott: ~130 km de Phoenix.
    get "/v1/cafes/top", params: { lat: 34.54, lng: -112.47 }
    assert_empty response.parsed_body["items"]
    assert_equal "Phoenix", response.parsed_body["area_name"]
  end

  test "top sin lat/lng sigue siendo Tijuana (y city explícita gana a lat/lng)" do
    setup_arizona
    get "/v1/cafes/top"
    assert_equal [ @tj.id ], response.parsed_body["items"].map { _1["id"] }
    assert_equal "Tijuana", response.parsed_body["area_name"]

    get "/v1/cafes/top", params: { city: "phoenix", **PHX }
    assert_equal [ @cartel.id, @lux.id ], response.parsed_body["items"].map { _1["id"] }
    assert_equal [ 1, 2 ], response.parsed_body["items"].map { _1["rank"] }

    # El rank de la ficha sigue siendo por ciudad y tipo.
    get "/v1/cafes/#{@tempe.id}"
    assert_equal 1, response.parsed_body["rank"]
    get "/v1/cafes/#{@lux.id}"
    assert_equal 2, response.parsed_body["rank"]
  end

  test "feed nearby: check-ins dentro del radio, de cualquier ciudad, con area_name" do
    setup_arizona
    get "/v1/feed", params: { scope: "nearby", **PHX }
    assert_response :ok
    body = response.parsed_body
    assert_equal [ @cartel.id, @lux.id, @tempe.id ].sort, body["items"].map { _1["cafe"]["id"] }.uniq.sort
    assert_equal "Phoenix", body["area_name"]

    get "/v1/feed", params: { scope: "nearby", **PHX, radius_km: 1 }
    assert_equal [ @cartel.id ], response.parsed_body["items"].map { _1["cafe"]["id"] }.uniq

    # Máximo 200 km: Tucson entra con 200, no con 100.
    get "/v1/feed", params: { scope: "nearby", **PHX, radius_km: 100 }
    assert_not_includes response.parsed_body["items"].map { _1["cafe"]["id"] }, @tucson.id
    get "/v1/feed", params: { scope: "nearby", **PHX, radius_km: 900 }
    ids = response.parsed_body["items"].map { _1["cafe"]["id"] }
    assert_includes ids, @tucson.id
    assert_not_includes ids, @tj.id
  end

  test "feed: scope=city y nearby sin lat/lng siguen siendo Tijuana" do
    setup_arizona
    [ { scope: "city" }, { scope: "nearby" }, {} ].each do |params|
      get "/v1/feed", params: params
      assert_equal [ @tj.id ], response.parsed_body["items"].map { _1["cafe"]["id"] }.uniq, params.inspect
      assert_equal "Tijuana", response.parsed_body["area_name"]
    end
  end

  test "feed nearby pagina con before" do
    setup_arizona
    get "/v1/feed", params: { scope: "nearby", **PHX }
    all = response.parsed_body["items"].map { _1["id"] }
    get "/v1/feed", params: { scope: "nearby", **PHX, before: all[4] }
    assert_equal all[5..], response.parsed_body["items"].map { _1["id"] }
  end
end
