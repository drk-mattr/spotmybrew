require "test_helper"

class CheckinsTest < ActionDispatch::IntegrationTest
  setup do
    @user = create_user
    @headers = sign_in(@user)
  end

  test "check-in en una cafetería nueva de Google" do
    stub_request(:get, "https://places.googleapis.com/v1/places/place_lamesa")
      .to_return(status: 200, body: places_fixture("details"), headers: { "Content-Type" => "application/json" })
    ENV["GOOGLE_PLACES_API_KEY"] = "test"

    assert_difference -> { Cafe.count } => 1, -> { Checkin.count } => 1 do
      post "/v1/checkins", params: { place_id: "place_lamesa", rating: 4.5, drink: "Latte" }, headers: @headers, as: :json
    end
    assert_response :created
    assert_equal 1, response.parsed_body["cafes_count"]
    assert_equal "Café La Mesa", response.parsed_body.dig("checkin", "cafe", "name")
  ensure
    ENV.delete("GOOGLE_PLACES_API_KEY")
  end

  test "check-in en cafetería existente por cafe_id" do
    cafe = create_cafe
    post "/v1/checkins", params: { cafe_id: cafe.id, rating: 4 }, headers: @headers, as: :json
    assert_response :created
  end

  test "calificación inválida regresa 422" do
    cafe = create_cafe
    post "/v1/checkins", params: { cafe_id: cafe.id, rating: 4.2 }, headers: @headers, as: :json
    assert_response :unprocessable_entity
  end

  test "solo puedo borrar mis check-ins" do
    cafe = create_cafe
    other = create_user(email: "ana@example.com", username: "ana")
    checkin = Checkin.create!(user: other, cafe: cafe, rating: 4)

    delete "/v1/checkins/#{checkin.id}", headers: @headers
    assert_response :not_found
  end

  test "feed de Tijuana y de amigos" do
    cafe = create_cafe
    ana = create_user(email: "ana@example.com", username: "ana")
    Checkin.create!(user: ana, cafe: cafe, rating: 5)

    get "/v1/feed", params: { scope: "city" }, headers: @headers
    assert_equal 1, response.parsed_body["items"].size

    get "/v1/feed", params: { scope: "friends" }, headers: @headers
    assert_equal 0, response.parsed_body["items"].size

    post "/v1/users/ana/follow", headers: @headers
    assert_response :created
    Follow.create!(follower: ana, followed: @user)

    get "/v1/feed", params: { scope: "friends" }, headers: @headers
    assert_equal 1, response.parsed_body["items"].size
  end
end
