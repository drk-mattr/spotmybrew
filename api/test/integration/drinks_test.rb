require "test_helper"

class DrinksTest < ActionDispatch::IntegrationTest
  setup do
    @rafa = create_user
    @ana = create_user(email: "ana@example.com", username: "ana")
    @milo = create_cafe(name: "Milo & Rocco", place_id: "place_milo", lat: 32.52, lng: -117.03)
    @norte = create_cafe(name: "Tostador Norte", place_id: "place_norte", lat: 32.60, lng: -117.10)
    @lejos = create_cafe(name: "Café Lejos", place_id: "place_lejos", lat: 32.40, lng: -116.90)
    @tap = Cafe.create!(name: "Tap Room", lat: 32.53, lng: -117.04, city: "tijuana", kind: "beer")
    @ensenada = Cafe.create!(name: "Café Ensenada", lat: 31.86, lng: -116.6, city: "ensenada")

    Checkin.create!(user: @rafa, cafe: @milo, rating: 4.5, drink: "Honey Cinnamon Latte")
    Checkin.create!(user: @ana, cafe: @milo, rating: 4, drink: "honey cinnamon latte")
    Checkin.create!(user: @rafa, cafe: @norte, rating: 5, drink: "Honey Cinnamon Latte Frío")
    Checkin.create!(user: @rafa, cafe: @tap, rating: 4, drink: "Honey Ale")
    Checkin.create!(user: @rafa, cafe: @ensenada, rating: 5, drink: "Honey Cinnamon Latte")
    Drink.find_or_add!(@lejos, "Honey Cinnamon Latte")
  end

  test "busca dónde hay una bebida, sin token y sin emails" do
    get "/v1/drinks/search", params: { q: "cinnamon latte" }
    assert_response :success
    items = response.parsed_body["items"]
    # Todas contienen la frase y es global (también Ensenada); desempata la calificación (Lejos aún no tiene).
    assert_equal [ @norte.id, @ensenada.id, @milo.id, @lejos.id ], items.map { _1["cafe"]["id"] }
    first = items.third
    assert_equal %w[category checkins_count id name rating_avg], first["drink"].keys.sort
    assert_equal "Honey Cinnamon Latte", first["drink"]["name"]
    assert_equal 2, first["drink"]["checkins_count"]
    assert_equal 4.25, first["drink"]["rating_avg"]
    assert_equal "Milo & Rocco", first["cafe"]["name"]
    assert_nil first["cafe"]["distance_m"]
    assert_not_includes response.body, "@example.com"
  end

  test "frase exacta gana a coincidencia por palabras, y la calificación desempata" do
    get "/v1/drinks/search", params: { q: "honey cinnamon latte" }
    assert_equal [ @ensenada.id, @milo.id, @lejos.id, @norte.id ], response.parsed_body["items"].map { _1["cafe"]["id"] }
  end

  test "acentos y mayúsculas no importan" do
    get "/v1/drinks/search", params: { q: "LATTE FRIO" }
    assert_equal [ @norte.id ], response.parsed_body["items"].map { _1["cafe"]["id"] }
  end

  test "filtra por tipo y ciudad" do
    get "/v1/drinks/search", params: { q: "honey", kind: "beer" }
    assert_equal [ @tap.id ], response.parsed_body["items"].map { _1["cafe"]["id"] }
    assert_equal "beer", response.parsed_body["items"].first["drink"]["category"]

    get "/v1/drinks/search", params: { q: "honey", city: "ensenada" }
    assert_equal [ @ensenada.id ], response.parsed_body["items"].map { _1["cafe"]["id"] }
  end

  test "con lat/lng trae distancia y desempata por cercanía" do
    Drink.find_or_add!(@norte, "Mocha")
    Drink.find_or_add!(@milo, "Mocha")
    get "/v1/drinks/search", params: { q: "mocha", lat: 32.52, lng: -117.03 }
    items = response.parsed_body["items"]
    assert_equal [ @milo.id, @norte.id ], items.map { _1["cafe"]["id"] }
    assert_equal 0, items.first["cafe"]["distance_m"]

    get "/v1/drinks/search", params: { q: "mocha", lat: 32.60, lng: -117.10 }
    assert_equal [ @norte.id, @milo.id ], response.parsed_body["items"].map { _1["cafe"]["id"] }
  end

  test "sin lat/lng es global; con lat/lng primero los lugares cercanos (Phoenix)" do
    phx = Cafe.create!(name: "Cartel Coffee Lab", lat: 33.4484, lng: -112.0740, city: "Phoenix", city_name: "Phoenix", country_code: "US")
    Checkin.create!(user: @ana, cafe: phx, rating: 3, drink: "Honey Cinnamon Latte")

    get "/v1/drinks/search", params: { q: "honey cinnamon latte" }
    ids = response.parsed_body["items"].map { _1["cafe"]["id"] }
    assert_includes ids, phx.id
    assert_not_equal phx.id, ids.first

    get "/v1/drinks/search", params: { q: "honey cinnamon latte", lat: 33.4484, lng: -112.0740 }
    items = response.parsed_body["items"]
    assert_equal phx.id, items.first["cafe"]["id"]
    assert_equal "Phoenix", items.first["cafe"]["city_name"]
    assert_equal "US", items.first["cafe"]["country_code"]
    # Los de Tijuana/Ensenada siguen saliendo, después.
    assert_includes items.map { _1["cafe"]["id"] }, @milo.id
  end

  test "sin q no regresa nada" do
    get "/v1/drinks/search"
    assert_response :success
    assert_empty response.parsed_body["items"]
  end

  test "búsqueda no hace una consulta por resultado" do
    5.times { |i| Drink.find_or_add!(create_cafe(name: "C#{i}", place_id: "c#{i}"), "Honey Cinnamon Latte") }
    count = 0
    counter = ->(*, payload) { count += 1 unless payload[:name].in?(%w[SCHEMA TRANSACTION]) || payload[:cached] }
    ActiveSupport::Notifications.subscribed(counter, "sql.active_record") { get "/v1/drinks/search", params: { q: "latte" } }
    assert_equal 9, response.parsed_body["items"].size
    assert_operator count, :<=, 4
  end

  test "suggest agrupa nombres distintos con cuántos lugares los tienen" do
    get "/v1/drinks/suggest", params: { q: "cinnamon" }
    assert_response :success
    items = response.parsed_body["items"]
    assert_equal [ "Honey Cinnamon Latte", "Honey Cinnamon Latte Frío" ], items.map { _1["name"] }
    assert_equal [ 3, 1 ], items.map { _1["places_count"] }

    get "/v1/drinks/suggest", params: { q: "honey", kind: "beer" }
    assert_equal [ { "name" => "Honey Ale", "places_count" => 1 } ], response.parsed_body["items"]

    get "/v1/drinks/suggest"
    assert_equal "Honey Cinnamon Latte", response.parsed_body["items"].first["name"]
  end

  test "menú del lugar, público" do
    Drink.find_or_add!(@milo, "Americano")
    get "/v1/cafes/#{@milo.id}/drinks"
    assert_response :success
    items = response.parsed_body["items"]
    assert_equal [ "Honey Cinnamon Latte", "Americano" ], items.map { _1["name"] }
    assert_equal [ 2, 0 ], items.map { _1["checkins_count"] }
  end

  test "agregar bebida al menú pide sesión y es idempotente" do
    post "/v1/cafes/#{@milo.id}/drinks", params: { name: "Americano" }, as: :json
    assert_response :unauthorized

    headers = sign_in(@rafa)
    post "/v1/cafes/#{@milo.id}/drinks", params: { name: "Americano" }, headers: headers, as: :json
    assert_response :created
    id = response.parsed_body["id"]
    assert_equal({ "id" => id, "name" => "Americano", "category" => "coffee", "rating_avg" => nil, "checkins_count" => 0, "favorited" => false }, response.parsed_body)

    post "/v1/cafes/#{@milo.id}/drinks", params: { name: " AMERICANO " }, headers: headers, as: :json
    assert_response :ok
    assert_equal id, response.parsed_body["id"]

    post "/v1/cafes/#{@milo.id}/drinks", params: { name: "A" }, headers: headers, as: :json
    assert_response :unprocessable_entity
  end

  test "el check-in trae drink_id" do
    post "/v1/checkins", params: { cafe_id: @lejos.id, rating: 4, drink: "honey cinnamon LATTE" }, headers: sign_in(@ana), as: :json
    assert_response :created
    checkin = response.parsed_body["checkin"]
    assert_equal "honey cinnamon LATTE", checkin["drink"]
    assert_equal Drink.find_by!(cafe: @lejos).id, checkin["drink_id"]

    post "/v1/checkins", params: { cafe_id: @norte.id, rating: 4 }, headers: sign_in(@ana), as: :json
    assert_response :created
    assert_nil response.parsed_body["checkin"]["drink_id"]
  end
end
