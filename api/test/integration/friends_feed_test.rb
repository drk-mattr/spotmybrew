require "test_helper"

class FriendsFeedTest < ActionDispatch::IntegrationTest
  setup do
    @rafa = create_user
    @ana = create_user(email: "ana@example.com", username: "ana")
    @luis = create_user(email: "luis@example.com", username: "luis")
    @headers = sign_in(@rafa)
    cafe = create_cafe
    @mine = Checkin.create!(user: @rafa, cafe: cafe, rating: 4)
    @anas = Checkin.create!(user: @ana, cafe: cafe, rating: 5)
    @luiss = Checkin.create!(user: @luis, cafe: cafe, rating: 3)
  end

  test "seguir de un solo lado no te hace amigo" do
    Follow.create!(follower: @rafa, followed: @ana)
    Follow.create!(follower: @luis, followed: @rafa)
    assert_equal [ @mine.id ], friends_feed_ids
  end

  test "follow mutuo sí sale en Amigos" do
    Follow.create!(follower: @rafa, followed: @ana)
    Follow.create!(follower: @ana, followed: @rafa)
    assert_equal [ @anas.id, @mine.id ], friends_feed_ids
  end

  test "dejar de seguir lo saca de Amigos" do
    Follow.create!(follower: @rafa, followed: @ana)
    Follow.create!(follower: @ana, followed: @rafa)
    Follow.find_by!(follower: @ana, followed: @rafa).destroy!
    assert_equal [ @mine.id ], friends_feed_ids
  end

  test "la ciudad sigue siendo de todos" do
    get "/v1/feed", params: { scope: "city" }
    assert_equal 3, response.parsed_body["items"].size
  end

  private
    def friends_feed_ids
      get "/v1/feed", params: { scope: "friends" }, headers: @headers
      assert_response :ok
      response.parsed_body["items"].map { _1["id"] }
    end
end
