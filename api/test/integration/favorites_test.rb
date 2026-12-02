require "test_helper"

class FavoritesTest < ActionDispatch::IntegrationTest
  setup do
    @rafa = create_user
    @ana = create_user(email: "ana@example.com", username: "ana")
    @cafe = create_cafe
    @sur = create_cafe(name: "Café Sur", place_id: "place_sur", lat: 32.50, lng: -117.00)
    Checkin.create!(user: @ana, cafe: @cafe, rating: 4.5, drink: "Latte")
    @latte = @cafe.drinks.first
    @headers = sign_in(@rafa)
  end

  test "pide sesión" do
    post "/v1/cafes/#{@cafe.id}/favorite"
    assert_response :unauthorized
    delete "/v1/drinks/#{@latte.id}/favorite"
    assert_response :unauthorized
    get "/v1/me/favorites"
    assert_response :unauthorized
  end

  test "guardar y quitar lugares y bebidas es idempotente" do
    2.times do
      post "/v1/cafes/#{@cafe.id}/favorite", headers: @headers
      assert_response :ok
      assert_equal({ "favorited" => true }, response.parsed_body)
      post "/v1/drinks/#{@latte.id}/favorite", headers: @headers
      assert_equal({ "favorited" => true }, response.parsed_body)
    end
    assert_equal 2, Favorite.count

    2.times do
      delete "/v1/cafes/#{@cafe.id}/favorite", headers: @headers
      assert_response :ok
      assert_equal({ "favorited" => false }, response.parsed_body)
    end
    assert_equal [ "Drink" ], Favorite.pluck(:favoritable_type)

    post "/v1/cafes/0/favorite", headers: @headers
    assert_response :not_found
    post "/v1/drinks/0/favorite", headers: @headers
    assert_response :not_found
  end

  test "mis favoritos por tipo, con distancia y favorited_at, solo los míos" do
    Favorite.create!(user: @rafa, favoritable: @sur)
    Favorite.create!(user: @rafa, favoritable: @cafe)
    Favorite.create!(user: @rafa, favoritable: @latte)
    Favorite.create!(user: @ana, favoritable: @sur)

    get "/v1/me/favorites", params: { type: "cafe", lat: 32.5149, lng: -117.0382 }, headers: @headers
    assert_response :ok
    body = response.parsed_body
    assert_nil body["next_before"]
    assert_equal [ @cafe.id, @sur.id ], body["items"].map { _1["id"] }
    first = body["items"].first
    assert_equal 0, first["distance_m"]
    assert_equal 1, first["rank"]
    assert_equal true, first["favorited"]
    assert first["favorited_at"].present?

    get "/v1/me/favorites", params: { type: "drink" }, headers: @headers
    item = response.parsed_body["items"].first
    assert_equal %w[cafe drink favorited_at], item.keys.sort
    assert_equal "Latte", item.dig("drink", "name")
    assert_equal true, item.dig("drink", "favorited")
    assert_equal @cafe.id, item.dig("cafe", "id")
    assert_nil item.dig("cafe", "distance_m")

    get "/v1/me/favorites", headers: @headers
    body = response.parsed_body
    assert_equal %w[cafes drinks], body.keys.sort
    assert_equal 2, body["cafes"].size
    assert_equal 1, body["drinks"].size

    get "/v1/me/favorites", headers: sign_in(@ana)
    assert_equal [ @sur.id ], response.parsed_body["cafes"].map { _1["id"] }
    assert_empty response.parsed_body["drinks"]

    get "/v1/me/favorites", params: { type: "vino" }, headers: @headers
    assert_response :unprocessable_entity
  end

  test "paginado de 30 por id del favorito" do
    cafes = 32.times.map { |i| create_cafe(name: "Café #{i}", place_id: "p#{i}") }
    cafes.each { Favorite.create!(user: @rafa, favoritable: _1) }

    get "/v1/me/favorites", params: { type: "cafe" }, headers: @headers
    body = response.parsed_body
    assert_equal 30, body["items"].size
    assert_equal cafes.last.id, body["items"].first["id"]
    assert body["next_before"]

    get "/v1/me/favorites", params: { type: "cafe", before: body["next_before"] }, headers: @headers
    assert_equal [ cafes[1].id, cafes[0].id ], response.parsed_body["items"].map { _1["id"] }
    assert_nil response.parsed_body["next_before"]
  end

  test "favorited aparece en lugares y bebidas solo con sesión" do
    Favorite.create!(user: @rafa, favoritable: @cafe)
    Favorite.create!(user: @rafa, favoritable: @latte)

    get "/v1/cafes/#{@cafe.id}", headers: @headers
    assert_equal true, response.parsed_body["favorited"]
    get "/v1/cafes/#{@sur.id}", headers: @headers
    assert_equal false, response.parsed_body["favorited"]
    get "/v1/cafes/#{@cafe.id}"
    refute response.parsed_body.key?("favorited")

    get "/v1/cafes/top", headers: @headers
    assert_equal [ true ], response.parsed_body["items"].map { _1["favorited"] }
    get "/v1/cafes/map", headers: @headers
    assert_equal true, response.parsed_body["items"].first["favorited"]
    get "/v1/cafes/map", params: { lat: 32.5149, lng: -117.0382, radius_m: 20_000 }, headers: @headers
    assert_equal [ true, false ], response.parsed_body["items"].map { _1["favorited"] }

    get "/v1/cafes/#{@cafe.id}/drinks", headers: @headers
    assert_equal true, response.parsed_body["items"].first["favorited"]
    get "/v1/drinks/search", params: { q: "latte" }, headers: @headers
    item = response.parsed_body["items"].first
    assert_equal true, item.dig("drink", "favorited")
    assert_equal true, item.dig("cafe", "favorited")
    get "/v1/drinks/search", params: { q: "latte" }
    refute response.parsed_body["items"].first["drink"].key?("favorited")
  end

  test "el mapa no hace una consulta por lugar para favorited" do
    3.times { |i| Favorite.create!(user: @rafa, favoritable: create_cafe(name: "A#{i}", place_id: "a#{i}")) }
    few = count_queries { get "/v1/cafes/map", params: { lat: 32.5149, lng: -117.0382, radius_m: 1000 }, headers: @headers }
    10.times { |i| Favorite.create!(user: @rafa, favoritable: create_cafe(name: "B#{i}", place_id: "b#{i}")) }
    many = count_queries { get "/v1/cafes/map", params: { lat: 32.5149, lng: -117.0382, radius_m: 1000 }, headers: @headers }
    assert_equal 14, response.parsed_body["items"].size
    assert_equal few, many
  end

  test "mis favoritos sin una consulta por favorito" do
    3.times { |i| Favorite.create!(user: @rafa, favoritable: create_cafe(name: "A#{i}", place_id: "a#{i}")) }
    few = count_queries { get "/v1/me/favorites", headers: @headers }
    10.times do |i|
      cafe = create_cafe(name: "B#{i}", place_id: "b#{i}")
      Favorite.create!(user: @rafa, favoritable: cafe)
      Favorite.create!(user: @rafa, favoritable: Drink.find_or_add!(cafe, "Mocha"))
    end
    many = count_queries { get "/v1/me/favorites", headers: @headers }
    assert_equal 13, response.parsed_body["cafes"].size
    assert_equal 10, response.parsed_body["drinks"].size
    assert_operator many, :<=, few + 4, "la parte de bebidas agrega un número fijo de consultas"
  end

  test "borrar lugar, bebida o cuenta borra sus favoritos" do
    Favorite.create!(user: @rafa, favoritable: @sur)
    Favorite.create!(user: @rafa, favoritable: @latte)
    Favorite.create!(user: @ana, favoritable: @cafe)

    @latte.destroy!
    assert_equal 2, Favorite.count
    @sur.destroy!
    assert_equal 1, Favorite.count

    delete "/v1/me", params: { confirm: "ELIMINAR" }, headers: sign_in(@ana), as: :json
    assert_response :no_content
    assert_equal 0, Favorite.count
  end

  private
    def count_queries(&block)
      count = 0
      counter = ->(*, payload) { count += 1 unless payload[:name].in?(%w[SCHEMA TRANSACTION]) || payload[:cached] }
      ActiveSupport::Notifications.subscribed(counter, "sql.active_record", &block)
      count
    end
end
