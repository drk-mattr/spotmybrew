require "test_helper"

class LikesTest < ActionDispatch::IntegrationTest
  PNG = Base64.decode64("iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==")

  setup do
    @rafa = create_user
    @ana = create_user(email: "ana@example.com", username: "ana")
    @cafe = create_cafe(name: "Café La Mesa")
    @checkin = Checkin.create!(user: @ana, cafe: @cafe, rating: 4.5, drink: "Latte")
    @headers = sign_in(@rafa)
    @ana_headers = sign_in(@ana)
  end

  test "dar y quitar like pide sesión" do
    post "/v1/checkins/#{@checkin.id}/like"
    assert_response :unauthorized
    delete "/v1/checkins/#{@checkin.id}/like"
    assert_response :unauthorized
  end

  test "like y unlike son idempotentes y mantienen el contador" do
    2.times do
      post "/v1/checkins/#{@checkin.id}/like", headers: @headers
      assert_response :ok
      assert_equal({ "liked" => true, "likes_count" => 1 }, response.parsed_body)
    end
    assert_equal 1, Like.count

    post "/v1/checkins/#{@checkin.id}/like", headers: @ana_headers
    assert_equal 2, response.parsed_body["likes_count"]

    2.times do
      delete "/v1/checkins/#{@checkin.id}/like", headers: @headers
      assert_response :ok
      assert_equal({ "liked" => false, "likes_count" => 1 }, response.parsed_body)
    end
    assert_equal 1, @checkin.reload.likes_count

    post "/v1/checkins/0/like", headers: @headers
    assert_response :not_found
  end

  test "422 si hay un bloqueo en cualquier dirección" do
    Block.create!(blocker: @ana, blocked: @rafa)
    post "/v1/checkins/#{@checkin.id}/like", headers: @headers
    assert_response :unprocessable_entity

    Block.delete_all
    Block.create!(blocker: @rafa, blocked: @ana)
    post "/v1/checkins/#{@checkin.id}/like", headers: @headers
    assert_response :unprocessable_entity
    assert_equal 0, @checkin.reload.likes_count
  end

  test "el check-in trae likes_count siempre y liked solo con sesión" do
    Like.create!(user: @rafa, checkin: @checkin)
    other = Checkin.create!(user: @ana, cafe: @cafe, rating: 3, drink: "Té")

    get "/v1/feed", params: { scope: "city" }
    items = response.parsed_body["items"].index_by { _1["id"] }
    assert_equal 1, items[@checkin.id]["likes_count"]
    refute items[@checkin.id].key?("liked")

    [ "/v1/feed?scope=city", "/v1/cafes/#{@cafe.id}/checkins", "/v1/users/ana/checkins" ].each do |path|
      get path, headers: @headers
      items = response.parsed_body["items"].index_by { _1["id"] }
      assert_equal true, items[@checkin.id]["liked"], path
      assert_equal false, items[other.id]["liked"], path
      assert_equal 0, items[other.id]["likes_count"], path
    end

    post "/v1/checkins", params: { cafe_id: @cafe.id, rating: 4, drink: "Mocha" }, headers: @headers, as: :json
    assert_equal 0, response.parsed_body.dig("checkin", "likes_count")
    assert_equal false, response.parsed_body.dig("checkin", "liked")
  end

  test "el feed no hace una consulta por check-in para liked" do
    3.times { |i| Checkin.create!(user: @ana, cafe: create_cafe(name: "A#{i}", place_id: "pa#{i}"), rating: 4) }
    few = count_queries { get "/v1/feed", params: { scope: "city" }, headers: @headers }
    10.times do |i|
      c = Checkin.create!(user: @ana, cafe: create_cafe(name: "B#{i}", place_id: "pb#{i}"), rating: 4)
      Like.create!(user: @rafa, checkin: c) if i.even?
    end
    many = count_queries { get "/v1/feed", params: { scope: "city" }, headers: @headers }
    assert_equal 14, response.parsed_body["items"].size
    assert_equal few, many
  end

  test "lista pública de quién dio like, paginada y sin correos" do
    people = 32.times.map { |i| create_user(email: "u#{i}@example.com", username: "usr#{i}") }
    people.each { Like.create!(user: _1, checkin: @checkin) }

    get "/v1/checkins/#{@checkin.id}/likes"
    assert_response :ok
    body = response.parsed_body
    assert_equal 30, body["items"].size
    assert_equal "usr31", body["items"].first["username"]
    refute body["items"].first.key?("following")
    assert body["next_before"]
    assert_not_includes response.body, "@example.com"

    get "/v1/checkins/#{@checkin.id}/likes", params: { before: body["next_before"] }
    assert_equal %w[usr1 usr0], response.parsed_body["items"].map { _1["username"] }
    assert_nil response.parsed_body["next_before"]

    Follow.create!(follower: @rafa, followed: people.last)
    Block.create!(blocker: people.first, blocked: @rafa)
    get "/v1/checkins/#{@checkin.id}/likes", headers: @headers
    assert_equal true, response.parsed_body["items"].first["following"]
    get "/v1/checkins/#{@checkin.id}/likes", params: { before: response.parsed_body["next_before"] }, headers: @headers
    assert_equal %w[usr1], response.parsed_body["items"].map { _1["username"] }, "sin quien me bloqueó"
  end

  test "la lista de likes no hace una consulta por persona" do
    3.times { |i| Like.create!(user: create_user(email: "a#{i}@example.com", username: "aaa#{i}"), checkin: @checkin) }
    few = count_queries { get "/v1/checkins/#{@checkin.id}/likes", headers: @headers }
    10.times { |i| Like.create!(user: create_user(email: "b#{i}@example.com", username: "bbb#{i}"), checkin: @checkin) }
    many = count_queries { get "/v1/checkins/#{@checkin.id}/likes", headers: @headers }
    assert_equal 13, response.parsed_body["items"].size
    assert_equal few, many
  end

  # Notificaciones

  test "dar like avisa al autor con la calificación como subject" do
    @checkin.photo.attach(io: StringIO.new(PNG), filename: "f.png", content_type: "image/png")
    post "/v1/checkins/#{@checkin.id}/like", headers: @headers

    get "/v1/notifications", headers: @ana_headers
    item = response.parsed_body["items"].first
    assert_equal "like", item["kind"]
    assert_equal "rafa", item.dig("actor", "username")
    subject = item["subject"]
    assert_equal %w[cafe drink id photo_url public_id rating type], subject.keys.sort
    assert_equal "checkin", subject["type"]
    assert_equal @checkin.id, subject["id"]
    assert_equal({ "id" => @cafe.id, "slug" => "cafe-la-mesa-tijuana", "handle" => "cafe-la-mesa", "name" => "Café La Mesa", "kind" => "coffee" }, subject["cafe"])
    assert_equal "Latte", subject["drink"]
    assert_equal 4.5, subject["rating"]
    assert subject["photo_url"].present?
    assert_not_includes response.body, "@example.com"
  end

  test "dedupe por (actor, check-in) y nada para uno mismo" do
    post "/v1/checkins/#{@checkin.id}/like", headers: @headers
    delete "/v1/checkins/#{@checkin.id}/like", headers: @headers
    travel 2.days do
      post "/v1/checkins/#{@checkin.id}/like", headers: @headers
    end
    assert_equal 1, Notification.where(kind: "like").count

    post "/v1/checkins/#{@checkin.id}/like", headers: @ana_headers
    assert_equal 2, @checkin.reload.likes_count
    assert_equal 1, Notification.where(kind: "like").count

    other = Checkin.create!(user: @ana, cafe: @cafe, rating: 3, drink: "Té")
    post "/v1/checkins/#{other.id}/like", headers: @headers
    assert_equal 2, Notification.where(kind: "like", recipient: @ana).count
  end

  test "avisos de like sin una consulta por aviso" do
    3.times do |i|
      c = Checkin.create!(user: @ana, cafe: create_cafe(name: "A#{i}", place_id: "pa#{i}"), rating: 4)
      c.photo.attach(io: StringIO.new(PNG), filename: "f.png", content_type: "image/png")
      Like.create!(user: create_user(email: "a#{i}@example.com", username: "aaa#{i}"), checkin: c)
    end
    Follow.create!(follower: @rafa, followed: @ana)
    few = count_queries { get "/v1/notifications", headers: @ana_headers }
    10.times do |i|
      c = Checkin.create!(user: @ana, cafe: create_cafe(name: "B#{i}", place_id: "pb#{i}"), rating: 4)
      c.photo.attach(io: StringIO.new(PNG), filename: "f.png", content_type: "image/png")
      Like.create!(user: create_user(email: "b#{i}@example.com", username: "bbb#{i}"), checkin: c)
    end
    many = count_queries { get "/v1/notifications", headers: @ana_headers }
    assert_equal 14, response.parsed_body["items"].size
    assert_equal few, many
    assert_operator many, :<=, 14
  end

  test "borrar el check-in borra sus likes y avisos" do
    post "/v1/checkins/#{@checkin.id}/like", headers: @headers
    delete "/v1/checkins/#{@checkin.id}", headers: @ana_headers
    assert_response :no_content
    assert_equal 0, Like.count
    assert_equal 0, Notification.where(kind: "like").count
  end

  # Bloqueos y cuentas

  test "bloquear quita los likes entre los dos en ambos sentidos y corrige contadores" do
    mine = Checkin.create!(user: @rafa, cafe: @cafe, rating: 4)
    luis = create_user(email: "luis@example.com", username: "luis")
    Like.create!(user: @rafa, checkin: @checkin)
    Like.create!(user: luis, checkin: @checkin)
    Like.create!(user: @ana, checkin: mine)
    Like.create!(user: luis, checkin: mine)

    post "/v1/users/ana/block", headers: @headers
    assert_response :created
    assert_equal 1, @checkin.reload.likes_count
    assert_equal 1, mine.reload.likes_count
    assert_equal [ luis.id, luis.id ], Like.pluck(:user_id)
    assert_equal 0, Notification.where(kind: "like", actor: [ @rafa, @ana ]).count
    assert_equal 2, Notification.where(kind: "like", actor: luis).count
  end

  test "borrar la cuenta quita sus likes y corrige contadores" do
    mine = Checkin.create!(user: @rafa, cafe: @cafe, rating: 4)
    Like.create!(user: @rafa, checkin: @checkin)
    Like.create!(user: @ana, checkin: mine)

    delete "/v1/me", params: { confirm: "ELIMINAR" }, headers: @headers, as: :json
    assert_response :no_content
    assert_equal 0, Like.count
    assert_equal 0, @checkin.reload.likes_count
    assert_equal 0, Notification.where(kind: "like").count
  end

  private
    def count_queries(&block)
      count = 0
      counter = ->(*, payload) { count += 1 unless payload[:name].in?(%w[SCHEMA TRANSACTION]) || payload[:cached] }
      ActiveSupport::Notifications.subscribed(counter, "sql.active_record", &block)
      count
    end
end
