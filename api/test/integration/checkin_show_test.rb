require "test_helper"

class CheckinShowTest < ActionDispatch::IntegrationTest
  setup do
    @rafa = create_user
    @ana = User.create!(email: "ana@example.com", username: "ana", comments_enabled: true)
    @cafe = create_cafe(name: "Café X")
    @checkin = Checkin.create!(user: @ana, cafe: @cafe, rating: 4.5, drink: "Latte")
    @headers = sign_in(@rafa)
  end

  test "público con la forma del feed; con sesión trae liked y reposted" do
    Like.create!(user: @rafa, checkin: @checkin)
    Comment.create!(checkin: @checkin, user: @rafa, body: "Hola")

    get "/v1/checkins/#{@checkin.id}"
    assert_response :ok
    body = response.parsed_body
    assert_equal @checkin.id, body["id"]
    assert_equal 1, body["likes_count"]
    assert_equal 1, body["comments_count"]
    assert_equal true, body["comments_enabled"]
    assert_equal 0, body["reposts_count"]
    assert_equal false, body["by_owner"]
    assert_not body.key?("liked")

    get "/v1/checkins/#{@checkin.id}", headers: @headers
    assert_equal true, response.parsed_body["liked"]
    assert_equal false, response.parsed_body["reposted"]
  end

  test "404 si no existe, si el autor está baneado o si hay bloqueo en cualquier dirección" do
    get "/v1/checkins/0"
    assert_response :not_found

    Block.create!(blocker: @ana, blocked: @rafa)
    get "/v1/checkins/#{@checkin.id}", headers: @headers
    assert_response :not_found
    Block.delete_all
    Block.create!(blocker: @rafa, blocked: @ana)
    get "/v1/checkins/#{@checkin.id}", headers: @headers
    assert_response :not_found
    get "/v1/checkins/#{@checkin.id}"
    assert_response :ok

    @ana.ban!
    get "/v1/checkins/#{@checkin.id}"
    assert_response :not_found
  end
end
