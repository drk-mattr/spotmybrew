require "test_helper"

class NotificationsTest < ActionDispatch::IntegrationTest
  setup do
    @ana = create_user(email: "ana@example.com", username: "ana")
    @rafa = create_user
    @headers = sign_in(@ana)
  end

  test "pide sesión" do
    get "/v1/notifications"
    assert_response :unauthorized
    get "/v1/notifications/unread_count"
    assert_response :unauthorized
    post "/v1/notifications/read"
    assert_response :unauthorized
  end

  test "seguir por el API avisa al otro usuario" do
    post "/v1/users/ana/follow", headers: sign_in(@rafa)
    assert_response :created

    get "/v1/notifications/unread_count", headers: @headers
    assert_equal({ "unread_count" => 1 }, response.parsed_body)

    get "/v1/me", headers: @headers
    assert_equal 1, response.parsed_body["unread_notifications"]
  end

  test "lista con el actor y si ya lo sigues, sin correos" do
    Follow.create!(follower: @rafa, followed: @ana)

    get "/v1/notifications", headers: @headers
    assert_response :ok
    body = response.parsed_body
    assert_equal 1, body["unread_count"]
    assert_nil body["next_before"]
    item = body["items"].first
    assert_equal %w[actor created_at id kind read subject], item.keys.sort
    assert_equal "follow", item["kind"]
    assert_equal false, item["read"]
    assert_nil item["subject"]
    assert_equal "rafa", item["actor"]["username"]
    assert_equal false, item["actor"]["following"]
    assert_equal 1, item["actor"]["following_count"]
    assert_equal 0, item["actor"]["followers_count"]
    assert_not_includes response.body, "@example.com"

    post "/v1/users/rafa/follow", headers: @headers
    get "/v1/notifications", headers: @headers
    assert_equal true, response.parsed_body["items"].first["actor"]["following"]
    assert_equal 1, response.parsed_body["items"].first["actor"]["followers_count"]
  end

  test "solo veo mis avisos" do
    Follow.create!(follower: @ana, followed: @rafa)
    get "/v1/notifications", headers: @headers
    assert_empty response.parsed_body["items"]
    assert_equal 0, response.parsed_body["unread_count"]
  end

  test "más nuevos primero y paginado de 30" do
    followers = 32.times.map { |i| create_user(email: "u#{i}@example.com", username: "usr#{i}") }
    followers.each { Follow.create!(follower: _1, followed: @ana) }

    get "/v1/notifications", headers: @headers
    body = response.parsed_body
    assert_equal 30, body["items"].size
    assert_equal "usr31", body["items"].first["actor"]["username"]
    assert_equal 32, body["unread_count"]
    assert body["next_before"]

    get "/v1/notifications", params: { before: body["next_before"] }, headers: @headers
    assert_equal %w[usr1 usr0], response.parsed_body["items"].map { _1.dig("actor", "username") }
    assert_nil response.parsed_body["next_before"]
  end

  test "la lista no hace una consulta por aviso" do
    3.times { |i| Follow.create!(follower: create_user(email: "a#{i}@example.com", username: "aaa#{i}"), followed: @ana) }
    few = count_queries { get "/v1/notifications", headers: @headers }

    10.times { |i| Follow.create!(follower: create_user(email: "b#{i}@example.com", username: "bbb#{i}"), followed: @ana) }
    many = count_queries { get "/v1/notifications", headers: @headers }
    assert_equal 13, response.parsed_body["items"].size
    assert_equal few, many
    assert_operator many, :<=, 10
  end

  test "marcar algunas o todas como leídas" do
    luis = create_user(email: "luis@example.com", username: "luis")
    Follow.create!(follower: @rafa, followed: @ana)
    Follow.create!(follower: luis, followed: @ana)
    first, second = @ana.notifications.order(:id).to_a

    post "/v1/notifications/read", params: { ids: [ first.id ] }, headers: @headers, as: :json
    assert_response :ok
    assert_equal({ "unread_count" => 1 }, response.parsed_body)
    assert first.reload.read?
    refute second.reload.read?

    post "/v1/notifications/read", headers: @headers
    assert_equal 0, response.parsed_body["unread_count"]
    assert second.reload.read?

    get "/v1/notifications", headers: @headers
    assert response.parsed_body["items"].all? { _1["read"] }
  end

  test "no puedo marcar avisos ajenos" do
    other = Notification.deliver(recipient: @rafa, actor: @ana, kind: "follow")
    post "/v1/notifications/read", params: { ids: [ other.id ] }, headers: @headers, as: :json
    refute other.reload.read?
  end

  private
    def count_queries(&block)
      count = 0
      counter = ->(*, payload) { count += 1 unless payload[:name].in?(%w[SCHEMA TRANSACTION]) || payload[:cached] }
      ActiveSupport::Notifications.subscribed(counter, "sql.active_record", &block)
      count
    end
end
