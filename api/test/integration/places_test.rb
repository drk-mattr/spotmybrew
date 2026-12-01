require "test_helper"

class PlacesTest < ActionDispatch::IntegrationTest
  setup do
    @headers = sign_in(create_user)
    ENV["GOOGLE_PLACES_API_KEY"] = "test"
  end

  teardown { ENV.delete("GOOGLE_PLACES_API_KEY") }

  test "nearby combina Google con nuestros promedios" do
    cafe = create_cafe
    Checkin.create!(user: create_user(email: "ana@example.com", username: "ana"), cafe: cafe, rating: 5)

    stub_request(:post, "https://places.googleapis.com/v1/places:searchNearby")
      .to_return(status: 200, body: places_fixture("nearby"), headers: { "Content-Type" => "application/json" })

    get "/v1/places/nearby", params: { lat: 32.5149, lng: -117.0382 }, headers: @headers
    assert_response :ok

    items = response.parsed_body["items"]
    assert_equal "google", response.parsed_body["source"]
    assert_equal "Tostador Norte", items.first["name"]
    assert_equal 5.0, items.first["rating_avg"]
    assert_equal 0, items.first["distance_m"]
  end

  test "si Google falla usa nuestras cafeterías" do
    create_cafe
    stub_request(:post, "https://places.googleapis.com/v1/places:searchNearby").to_return(status: 500)

    get "/v1/places/nearby", params: { lat: 32.5149, lng: -117.0382 }, headers: @headers
    assert_response :ok
    assert_equal "local", response.parsed_body["source"]
    assert_equal 1, response.parsed_body["items"].size
  end

  test "nearby sin coordenadas regresa 400" do
    get "/v1/places/nearby", headers: @headers
    assert_response :bad_request
  end

  test "top ordena por score" do
    good = create_cafe(name: "Muchas buenas", place_id: "a")
    lucky = create_cafe(name: "Una de cinco", place_id: "b")
    6.times { |i| Checkin.create!(user: create_user(email: "u#{i}@example.com", username: "user#{i}"), cafe: good, rating: 4.5) }
    Checkin.create!(user: create_user(email: "x@example.com", username: "xuser"), cafe: lucky, rating: 5)

    get "/v1/cafes/top", headers: @headers
    assert_equal [ "Muchas buenas", "Una de cinco" ], response.parsed_body["items"].map { _1["name"] }
  end
end
