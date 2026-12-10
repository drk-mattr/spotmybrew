require "test_helper"

class PublicAccessTest < ActionDispatch::IntegrationTest
  setup do
    @rafa = create_user
    @ana = create_user(email: "ana@example.com", username: "ana")
    @norte = create_cafe
    @sur = create_cafe(name: "Café Sur", place_id: "place_sur", lat: 32.50, lng: -117.00)
    @nuevo = create_cafe(name: "Café Nuevo", place_id: "place_nuevo")
    @ensenada = Cafe.create!(name: "Café Ensenada", lat: 31.86, lng: -116.6, city: "ensenada")
    Checkin.create!(user: @rafa, cafe: @norte, rating: 5, note: "Muy bueno")
    Checkin.create!(user: @ana, cafe: @norte, rating: 4.5)
    Checkin.create!(user: @ana, cafe: @sur, rating: 3)
    Checkin.create!(user: @ana, cafe: @ensenada, rating: 4)
    Follow.create!(follower: @rafa, followed: @ana)
  end

  test "lectura de cafeterías sin token" do
    get "/v1/cafes/#{@norte.id}"
    assert_response :success
    assert_equal "Tostador Norte", response.parsed_body["name"]
    assert_equal 1, response.parsed_body["rank"]

    get "/v1/cafes/#{@norte.id}/checkins"
    assert_response :success
    assert_equal 2, response.parsed_body["items"].size

    get "/v1/cafes/top"
    assert_response :success
    assert_equal [ @norte.id, @sur.id ], response.parsed_body["items"].map { _1["id"] }
  end

  test "mapa: solo cafeterías calificadas de la ciudad, con campos ligeros" do
    get "/v1/cafes/map", params: { city: "tijuana" }
    assert_response :success
    items = response.parsed_body["items"]
    assert_equal [ @norte.id, @sur.id ], items.map { _1["id"] }
    assert_equal [ 1, 2 ], items.map { _1["rank"] }
    assert_equal %w[address checkins_count id kind lat lng name photo_url rank rating_avg slug], items.first.keys.sort
    assert_equal 4.75, items.first["rating_avg"]
    assert_equal 2, items.first["checkins_count"]
    assert_in_delta 32.5149, items.first["lat"]

    get "/v1/cafes/map", params: { city: "ensenada" }
    assert_equal [ @ensenada.id ], response.parsed_body["items"].map { _1["id"] }
  end

  test "mapa no hace una consulta por cafetería" do
    png = Base64.decode64("iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==")
    6.times do |i|
      cafe = create_cafe(name: "Café #{i}", place_id: "place_#{i}")
      Checkin.create!(user: @rafa, cafe: cafe, rating: 4, photo: { io: StringIO.new(png), filename: "f#{i}.png", content_type: "image/png" })
    end

    count = 0
    counter = ->(*, payload) { count += 1 unless payload[:name].in?(%w[SCHEMA TRANSACTION]) || payload[:cached] }
    ActiveSupport::Notifications.subscribed(counter, "sql.active_record") { get "/v1/cafes/map" }
    assert_equal 8, response.parsed_body["items"].size
    assert response.parsed_body["items"].all? { _1["photo_url"].present? || _1["id"].in?([ @norte.id, @sur.id ]) }
    assert_operator count, :<=, 6
  end

  test "perfil público sin email ni campos privados" do
    get "/v1/users/ana"
    assert_response :success
    body = response.parsed_body
    assert_equal "ana", body["username"]
    assert_not body.key?("email")
    assert_not body.key?("needs_username")
    assert_not body.key?("following")
    assert_not_includes response.body, "@example.com"

    get "/v1/users/ana/checkins"
    assert_response :success
    assert_equal 3, response.parsed_body["items"].size
    assert_not_includes response.body, "@example.com"
  end

  test "con token se comporta como antes" do
    get "/v1/users/ana", headers: sign_in(@rafa)
    assert_response :success
    assert_equal true, response.parsed_body["following"]
    assert_not response.parsed_body.key?("email")
  end

  test "un token inválido en lectura pública no rompe" do
    get "/v1/cafes/#{@norte.id}", headers: { "Authorization" => "Bearer nope" }
    assert_response :success
  end

  test "feed de la ciudad es público; el de amigos no" do
    get "/v1/feed", params: { scope: "city" }
    assert_response :success
    assert_equal 3, response.parsed_body["items"].size
    assert_not_includes response.body, "@example.com"

    get "/v1/feed", params: { scope: "friends" }
    assert_response :unauthorized

    get "/v1/feed", params: { scope: "friends" }, headers: sign_in(@rafa)
    assert_response :success
  end

  test "lo que escribe o es privado sigue pidiendo sesión" do
    get "/v1/me"
    assert_response :unauthorized

    post "/v1/cafes", params: { cafe: { name: "X", lat: 32.5, lng: -117 } }, as: :json
    assert_response :unauthorized

    post "/v1/checkins", params: { cafe_id: @norte.id, rating: 4 }, as: :json
    assert_response :unauthorized

    delete "/v1/checkins/#{Checkin.first.id}"
    assert_response :unauthorized

    post "/v1/users/ana/follow"
    assert_response :unauthorized

    delete "/v1/users/ana/follow"
    assert_response :unauthorized

    post "/v1/uploads", params: { blob: { filename: "a.jpg" } }, as: :json
    assert_response :unauthorized

    get "/v1/places/nearby", params: { lat: 32.5, lng: -117 }
    assert_response :unauthorized
  end
end
