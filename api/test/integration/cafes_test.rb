require "test_helper"

class CafesTest < ActionDispatch::IntegrationTest
  PNG = Base64.decode64("iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==")

  setup do
    @user = create_user
    @headers = sign_in(@user)
    @ana = create_user(email: "ana@example.com", username: "ana")
    @norte = create_cafe
    @sur = create_cafe(name: "Café Sur", place_id: "place_sur", lat: 32.50, lng: -117.00)
    @nuevo = create_cafe(name: "Café Nuevo", place_id: "place_nuevo")
    Checkin.create!(user: @user, cafe: @norte, rating: 5)
    Checkin.create!(user: @ana, cafe: @norte, rating: 5)
    Checkin.create!(user: @user, cafe: @sur, rating: 3)
  end

  test "rank en el detalle coincide con el top" do
    get "/v1/cafes/top", headers: @headers
    assert_response :success
    items = response.parsed_body["items"]
    assert_equal [ @norte.id, @sur.id ], items.map { _1["id"] }
    assert_equal [ 1, 2 ], items.map { _1["rank"] }

    get "/v1/cafes/#{@sur.id}", headers: @headers
    assert_equal 2, response.parsed_body["rank"]

    get "/v1/cafes/#{@nuevo.id}", headers: @headers
    assert_response :success
    assert response.parsed_body.key?("rank")
    assert_nil response.parsed_body["rank"]
  end

  test "rank desempata igual que el top" do
    empate = create_cafe(name: "Café Empate", place_id: "place_empate")
    [ @sur, empate ].each { _1.update_columns(score: 3.5, checkins_count: 1) }

    get "/v1/cafes/top", headers: @headers
    top = response.parsed_body["items"].to_h { [ _1["id"], _1["rank"] ] }
    assert_equal({ @norte.id => 1, @sur.id => 2, empate.id => 3 }, top)

    [ @sur, empate ].each do |cafe|
      get "/v1/cafes/#{cafe.id}", headers: @headers
      assert_equal top[cafe.id], response.parsed_body["rank"]
    end
  end

  test "photo_url es la foto del check-in más reciente" do
    get "/v1/cafes/#{@norte.id}", headers: @headers
    assert_nil response.parsed_body["photo_url"]

    Checkin.create!(user: @ana, cafe: @sur, rating: 4, photo: photo("vieja.png"))
    Checkin.create!(user: create_user(email: "luis@example.com", username: "luis"), cafe: @sur, rating: 4, photo: photo("nueva.png"))
    Checkin.create!(user: create_user(email: "eva@example.com", username: "eva"), cafe: @sur, rating: 4)

    get "/v1/cafes/#{@sur.id}", headers: @headers
    url = response.parsed_body["photo_url"]
    assert_match %r{\Ahttps?://[^/]+/rails/active_storage/representations/}, url
    assert_includes url, "nueva.png"
    assert_not_includes url, "vieja.png"

    get "/v1/cafes/top", headers: @headers
    items = response.parsed_body["items"].index_by { _1["id"] }
    assert_equal url, items[@sur.id]["photo_url"]
    assert_nil items[@norte.id]["photo_url"]
  end

  test "top no hace una consulta por cafetería" do
    5.times do |i|
      cafe = create_cafe(name: "Café #{i}", place_id: "place_#{i}")
      Checkin.create!(user: @user, cafe: cafe, rating: 4, photo: photo("foto#{i}.png"))
    end

    queries = count_queries { get "/v1/cafes/top", headers: @headers }
    assert_equal 7, response.parsed_body["items"].size
    assert_operator queries, :<=, 8
  end

  test "distance_m con lat y lng" do
    get "/v1/cafes/#{@norte.id}", params: { lat: 32.5149, lng: -117.0382 }, headers: @headers
    assert_equal 0, response.parsed_body["distance_m"].to_i

    get "/v1/cafes/top", params: { lat: 32.5149, lng: -117.0382 }, headers: @headers
    items = response.parsed_body["items"].index_by { _1["id"] }
    assert_equal 0, items[@norte.id]["distance_m"].to_i
    assert_operator items[@sur.id]["distance_m"], :>, 1000

    get "/v1/cafes/#{@norte.id}", headers: @headers
    assert_nil response.parsed_body["distance_m"]

    get "/v1/cafes/#{@norte.id}", params: { lat: "abc", lng: -117 }, headers: @headers
    assert_nil response.parsed_body["distance_m"]
  end

  private
    def photo(filename)
      { io: StringIO.new(PNG), filename: filename, content_type: "image/png" }
    end

    def count_queries(&block)
      count = 0
      counter = ->(*, payload) { count += 1 unless payload[:name].in?(%w[SCHEMA TRANSACTION]) || payload[:cached] }
      ActiveSupport::Notifications.subscribed(counter, "sql.active_record", &block)
      count
    end
end
