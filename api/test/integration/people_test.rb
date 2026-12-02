require "test_helper"

class PeopleTest < ActionDispatch::IntegrationTest
  setup do
    @rafa = create_user
    @ana = create_user(email: "ana@example.com", username: "ana")
    @headers = sign_in(@rafa)
  end

  # Búsqueda

  test "busca por username o nombre sin acentos ni mayúsculas, sin correos" do
    jose = User.create!(email: "jose@example.com", username: "pepe", display_name: "José Álvarez")
    get "/v1/users/search", params: { q: "JOSE" }
    assert_response :ok
    assert_equal [ "pepe" ], response.parsed_body["items"].map { _1["username"] }
    assert_not_includes response.body, "@example.com"
    item = response.parsed_body["items"].first
    assert_equal jose.id, item["id"]
    refute item.key?("following"), "sin sesión no hay flags"

    get "/v1/users/search", params: { q: "alvar" }
    assert_equal [ "pepe" ], response.parsed_body["items"].map { _1["username"] }
    get "/v1/users/search", params: { q: "@an" }
    assert_equal [ "ana" ], response.parsed_body["items"].map { _1["username"] }
    get "/v1/users/search", params: { q: " " }
    assert_equal [], response.parsed_body["items"]
    get "/v1/users/search", params: { q: "%" }
    assert_equal [], response.parsed_body["items"]
  end

  test "primero los que empiezan con q, luego más seguidores" do
    mariana = create_user(email: "m@example.com", username: "mariana")
    juana = create_user(email: "j@example.com", username: "juana")
    luis = create_user(email: "l@example.com", username: "luis", display_name: "Ana Luisa")
    [ @rafa, @ana ].each { Follow.create!(follower: _1, followed: juana) }
    Follow.create!(follower: @rafa, followed: mariana)

    get "/v1/users/search", params: { q: "ana" }
    assert_equal %w[ana juana mariana luis], response.parsed_body["items"].map { _1["username"] }
    juana_item = response.parsed_body["items"][1]
    assert_equal 2, juana_item["followers_count"]

    get "/v1/users/search", params: { q: "ana", limit: 2 }
    assert_equal %w[ana juana], response.parsed_body["items"].map { _1["username"] }
    assert luis
  end

  test "con sesión trae flags y excluye bloqueos en los dos sentidos" do
    Follow.create!(follower: @rafa, followed: @ana)
    Follow.create!(follower: @ana, followed: @rafa)
    ann = create_user(email: "ann@example.com", username: "annie")
    anabel = create_user(email: "anabel@example.com", username: "anabel")
    Block.create!(blocker: @rafa, blocked: ann)
    Block.create!(blocker: anabel, blocked: @rafa)

    get "/v1/users/search", params: { q: "an" }, headers: @headers
    items = response.parsed_body["items"]
    assert_equal [ "ana" ], items.map { _1["username"] }
    assert_equal({ "following" => true, "follows_you" => true, "blocked" => false }, items.first.slice("following", "follows_you", "blocked"))

    get "/v1/users/search", params: { q: "an" }
    assert_equal %w[ana anabel annie], response.parsed_body["items"].map { _1["username"] }.sort
  end

  test "username search está reservado" do
    user = User.new(email: "s@example.com", username: "search")
    refute user.valid?
  end

  test "la búsqueda no hace una consulta por persona" do
    3.times { |i| create_user(email: "a#{i}@example.com", username: "pana#{i}") }
    few = count_queries { get "/v1/users/search", params: { q: "pana" }, headers: @headers }
    10.times { |i| create_user(email: "b#{i}@example.com", username: "panb#{i}") }
    many = count_queries { get "/v1/users/search", params: { q: "pan" }, headers: @headers }
    assert_equal 13, response.parsed_body["items"].size
    assert_equal few, many
  end

  # Seguidores y siguiendo

  test "las listas piden sesión" do
    get "/v1/users/ana/followers"
    assert_response :unauthorized
    get "/v1/users/ana/following"
    assert_response :unauthorized
    delete "/v1/users/ana/follower"
    assert_response :unauthorized
  end

  test "seguidores y siguiendo con follow_id y flags, sin correos" do
    luis = create_user(email: "luis@example.com", username: "luis", display_name: "Luis Peña")
    f1 = Follow.create!(follower: @rafa, followed: @ana)
    f2 = Follow.create!(follower: luis, followed: @ana)
    Follow.create!(follower: @ana, followed: luis)

    get "/v1/users/ana/followers", headers: @headers
    assert_response :ok
    body = response.parsed_body
    assert_nil body["next_before"]
    assert_equal %w[luis rafa], body["items"].map { _1["username"] }
    assert_equal [ f2.id, f1.id ], body["items"].map { _1["follow_id"] }
    assert_equal({ "following" => false, "follows_you" => false, "blocked" => false }, body["items"].first.slice("following", "follows_you", "blocked"))
    refute body["items"].last.key?("following"), "yo mismo sin flags"
    assert_not_includes response.body, "@example.com"

    get "/v1/users/ana/followers", params: { q: "pena" }, headers: @headers
    assert_equal %w[luis], response.parsed_body["items"].map { _1["username"] }

    get "/v1/users/ana/following", headers: @headers
    assert_equal %w[luis], response.parsed_body["items"].map { _1["username"] }

    get "/v1/users/nadie/followers", headers: @headers
    assert_response :not_found
  end

  test "paginado de 30 por follow_id, más recientes primero" do
    people = 32.times.map { |i| create_user(email: "u#{i}@example.com", username: "usr#{i}") }
    people.each { Follow.create!(follower: _1, followed: @ana) }

    get "/v1/users/ana/followers", headers: @headers
    body = response.parsed_body
    assert_equal 30, body["items"].size
    assert_equal "usr31", body["items"].first["username"]
    assert_equal body["items"].last["follow_id"], body["next_before"]

    get "/v1/users/ana/followers", params: { before: body["next_before"] }, headers: @headers
    assert_equal %w[usr1 usr0], response.parsed_body["items"].map { _1["username"] }
    assert_nil response.parsed_body["next_before"]
  end

  test "las listas excluyen bloqueos en los dos sentidos" do
    luis = create_user(email: "luis@example.com", username: "luis")
    mia = create_user(email: "mia@example.com", username: "mia")
    Follow.create!(follower: luis, followed: @ana)
    Follow.create!(follower: mia, followed: @ana)
    Block.create!(blocker: @rafa, blocked: luis)
    Block.create!(blocker: mia, blocked: @rafa)

    get "/v1/users/ana/followers", headers: @headers
    assert_empty response.parsed_body["items"]
    get "/v1/users/ana/followers", headers: sign_in(@ana)
    assert_equal %w[mia luis], response.parsed_body["items"].map { _1["username"] }
  end

  test "las listas no hacen una consulta por persona" do
    3.times { |i| Follow.create!(follower: create_user(email: "a#{i}@example.com", username: "aaa#{i}"), followed: @ana) }
    few = count_queries { get "/v1/users/ana/followers", headers: @headers }
    10.times { |i| Follow.create!(follower: create_user(email: "b#{i}@example.com", username: "bbb#{i}"), followed: @ana) }
    many = count_queries { get "/v1/users/ana/followers", headers: @headers }
    assert_equal 13, response.parsed_body["items"].size
    assert_equal few, many
    assert_operator many, :<=, 12
  end

  test "quitar seguidor borra su follow hacia mí" do
    Follow.create!(follower: @ana, followed: @rafa)
    Follow.create!(follower: @rafa, followed: @ana)

    delete "/v1/users/ana/follower", headers: @headers
    assert_response :no_content
    refute Follow.exists?(follower: @ana, followed: @rafa)
    assert Follow.exists?(follower: @rafa, followed: @ana), "yo la sigo igual"

    delete "/v1/users/ana/follower", headers: @headers
    assert_response :no_content
    delete "/v1/users/nadie/follower", headers: @headers
    assert_response :not_found
  end

  test "el perfil con sesión trae follows_you" do
    Follow.create!(follower: @ana, followed: @rafa)
    get "/v1/users/ana", headers: @headers
    assert_equal true, response.parsed_body["follows_you"]
    assert_equal false, response.parsed_body["following"]
    get "/v1/users/ana"
    refute response.parsed_body.key?("follows_you")
  end

  private
    def count_queries(&block)
      count = 0
      counter = ->(*, payload) { count += 1 unless payload[:name].in?(%w[SCHEMA TRANSACTION]) || payload[:cached] }
      ActiveSupport::Notifications.subscribed(counter, "sql.active_record", &block)
      count
    end
end
