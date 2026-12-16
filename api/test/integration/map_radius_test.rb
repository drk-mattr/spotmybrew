require "test_helper"

class MapRadiusTest < ActionDispatch::IntegrationTest
  CENTER = { lat: 32.5149, lng: -117.0382 }.freeze

  setup do
    @rafa = create_user
    @norte = create_cafe
    # ~550 m al norte, sin calificaciones.
    @cerca = create_cafe(name: "Café Cerca", place_id: "place_cerca", lat: 32.5199, lng: -117.0382)
    # ~1.6 km: dentro del cuadro de 2 km pero fuera del círculo de 1.2 km en diagonal.
    @esquina = create_cafe(name: "Café Esquina", place_id: "place_esquina", lat: 32.5249, lng: -117.0262)
    @lejos = create_cafe(name: "Café Lejos", place_id: "place_lejos", lat: 32.60, lng: -117.0382)
    @cerveza = Cafe.create!(name: "Cervecería", lat: 32.5160, lng: -117.0382, city: "tijuana", kind: "beer")
    @ensenada = Cafe.create!(name: "Café Ensenada", lat: 32.5150, lng: -117.0390, city: "ensenada")
    Checkin.create!(user: @rafa, cafe: @norte, rating: 5)
    Checkin.create!(user: @rafa, cafe: @cerveza, rating: 4)
  end

  test "todos los lugares dentro del radio, de cualquier ciudad, más cercano primero" do
    get "/v1/cafes/map", params: CENTER.merge(radius_m: 1200)
    assert_response :ok
    body = response.parsed_body
    assert_equal [ @norte.id, @ensenada.id, @cerveza.id, @cerca.id ], body["items"].map { _1["id"] }
    assert_equal({ "lat" => 32.5149, "lng" => -117.0382 }, body["center"])
    assert_equal 1200, body["radius_m"]

    norte, _ensenada, _cerveza, cerca = body["items"]
    assert_equal %w[address checkins_count distance_m id kind lat lng name photo_url rank rating_avg slug], norte.keys.sort
    assert_equal 0, norte["distance_m"]
    assert_equal 1, norte["rank"]
    assert_equal 5.0, norte["rating_avg"]
    assert_nil cerca["rank"], "sin calificaciones no tiene rank"
    assert_nil cerca["rating_avg"]
    assert_equal 0, cerca["checkins_count"]
    assert_in_delta 556, cerca["distance_m"], 5
  end

  test "filtra por kind" do
    get "/v1/cafes/map", params: CENTER.merge(radius_m: 1200, kind: "beer")
    assert_equal [ @cerveza.id ], response.parsed_body["items"].map { _1["id"] }
    assert_equal 1, response.parsed_body["items"].first["rank"]
  end

  test "el radio se ajusta a 100..20000" do
    get "/v1/cafes/map", params: CENTER.merge(radius_m: 5)
    assert_response :ok
    assert_equal 100, response.parsed_body["radius_m"]
    assert_equal [ @norte.id, @ensenada.id ], response.parsed_body["items"].map { _1["id"] }

    get "/v1/cafes/map", params: CENTER.merge(radius_m: 999_999)
    assert_equal 20_000, response.parsed_body["radius_m"]
    assert_includes response.parsed_body["items"].map { _1["id"] }, @lejos.id
  end

  test "422 sin coordenadas válidas o radio no numérico" do
    get "/v1/cafes/map", params: { radius_m: 1000 }
    assert_response :unprocessable_entity
    get "/v1/cafes/map", params: CENTER.merge(radius_m: "mucho")
    assert_response :unprocessable_entity
    get "/v1/cafes/map", params: { lat: 200, lng: 0, radius_m: 1000 }
    assert_response :unprocessable_entity
  end

  test "sin radius_m se queda como antes aunque mande lat/lng" do
    get "/v1/cafes/map", params: CENTER
    body = response.parsed_body
    assert_equal %w[items], body.keys
    assert_equal [ @norte.id, @cerveza.id ], body["items"].map { _1["id"] }
  end

  test "máximo 500" do
    rows = 510.times.map do |i|
      { name: "Café #{i}", slug: "cafe-#{i}", handle: "cafe-#{i}", lat: 32.5149 + (i * 0.000005), lng: -117.0382, city: "tijuana", kind: "coffee",
        created_at: Time.current, updated_at: Time.current }
    end
    Cafe.insert_all(rows)
    get "/v1/cafes/map", params: CENTER.merge(radius_m: 500)
    assert_equal 500, response.parsed_body["items"].size
  end

  test "no hace una consulta por lugar" do
    count = count_queries { get "/v1/cafes/map", params: CENTER.merge(radius_m: 20_000) }
    assert_equal 6, response.parsed_body["items"].size
    assert_operator count, :<=, 5
  end

  private
    def count_queries(&block)
      count = 0
      counter = ->(*, payload) { count += 1 unless payload[:name].in?(%w[SCHEMA TRANSACTION]) || payload[:cached] }
      ActiveSupport::Notifications.subscribed(counter, "sql.active_record", &block)
      count
    end
end
