require "test_helper"

class RepostsTest < ActionDispatch::IntegrationTest
  setup do
    @rafa = create_user
    @ana = create_user(email: "ana@example.com", username: "ana")
    @cafe = create_cafe(name: "Café X")
    @checkin = Checkin.create!(user: @ana, cafe: @cafe, rating: 4.5, drink: "Latte")
    @headers = sign_in(@rafa)
  end

  test "repost y quitarlo son idempotentes, con contador y un solo aviso" do
    post "/v1/checkins/#{@checkin.id}/repost"
    assert_response :unauthorized

    2.times do
      post "/v1/checkins/#{@checkin.id}/repost", headers: @headers
      assert_response :ok
      assert_equal({ "reposted" => true, "reposts_count" => 1 }, response.parsed_body)
    end
    2.times do
      delete "/v1/checkins/#{@checkin.id}/repost", headers: @headers
      assert_equal({ "reposted" => false, "reposts_count" => 0 }, response.parsed_body)
    end
    post "/v1/checkins/#{@checkin.id}/repost", headers: @headers
    assert_equal 1, @ana.notifications.where(kind: "repost").count, "dedupe por (actor, check-in)"

    get "/v1/notifications", headers: sign_in(@ana)
    item = response.parsed_body["items"].first
    assert_equal "repost", item["kind"]
    assert_equal({ "type" => "checkin", "id" => @checkin.id }, item["subject"].slice("type", "id"))
  end

  test "422 si es tuyo o hay bloqueo" do
    post "/v1/checkins/#{@checkin.id}/repost", headers: sign_in(@ana)
    assert_response :unprocessable_entity
    assert_equal "No puedes repostear tu propia calificación", response.parsed_body["error"]

    Block.create!(blocker: @ana, blocked: @rafa)
    post "/v1/checkins/#{@checkin.id}/repost", headers: @headers
    assert_response :unprocessable_entity
    assert_equal 0, @checkin.reload.reposts_count
  end

  test "bloquear quita los reposts entre los dos y sus avisos" do
    Repost.create!(user: @rafa, checkin: @checkin)
    Block.create!(blocker: @ana, blocked: @rafa)
    assert_equal 0, Repost.count
    assert_equal 0, @checkin.reload.reposts_count
    assert_equal 0, Notification.where(kind: "repost").count
  end

  test "el check-in trae reposts_count y, con sesión, reposted" do
    Repost.create!(user: @rafa, checkin: @checkin)
    get "/v1/feed", params: { scope: "city" }
    item = response.parsed_body["items"].first
    assert_equal 1, item["reposts_count"]
    assert_not item.key?("reposted")

    get "/v1/feed", params: { scope: "city" }, headers: @headers
    assert_equal true, response.parsed_body["items"].first["reposted"]
  end

  test "perfil: sus check-ins y sus reposts mezclados por fecha con cursor" do
    mine = travel_to(3.hours.ago) { Checkin.create!(user: @rafa, cafe: @cafe, rating: 3, drink: "Té") }
    travel_to(1.hour.ago) { Repost.create!(user: @rafa, checkin: @checkin) }
    newest = Checkin.create!(user: @rafa, cafe: @cafe, rating: 5, drink: "Moka")

    get "/v1/users/rafa/checkins", headers: sign_in(@ana)
    body = response.parsed_body
    assert_equal [ newest.id, @checkin.id, mine.id ], body["items"].map { _1["id"] }
    assert_nil body["items"].first["reposted_by"]
    assert_equal "rafa", body["items"].second["reposted_by"]["username"]
    assert_match(/\Ar\d+\z/, body["items"].second["feed_id"])
    assert_nil body["next_cursor"]

    # Apps viejas (before=<id>): solo sus check-ins, como antes.
    get "/v1/users/rafa/checkins", params: { before: newest.id }
    assert_equal [ mine.id ], response.parsed_body["items"].map { _1["id"] }
  end

  test "perfil: el cursor recorre todo sin repetir" do
    25.times { |i| travel_to((60 - i).minutes.ago) { Checkin.create!(user: @rafa, cafe: @cafe, rating: 4, drink: "Bebida #{i}") } }
    others = 5.times.map { |i| Checkin.create!(user: @ana, cafe: @cafe, rating: 3, drink: "Otra #{i}") }
    others.each_with_index { |c, i| travel_to((30 - i * 6).minutes.ago) { Repost.create!(user: @rafa, checkin: c) } }

    seen = []
    cursor = nil
    loop do
      get "/v1/users/rafa/checkins", params: { cursor: cursor }.compact
      body = response.parsed_body
      seen.concat(body["items"].map { _1["feed_id"] })
      cursor = body["next_cursor"]
      break unless cursor
    end
    assert_equal 30, seen.size
    assert_equal seen.uniq, seen
  end
end
