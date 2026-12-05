require "test_helper"

class SuperadminTest < ActionDispatch::IntegrationTest
  include ActiveJob::TestHelper

  setup do
    @old_env = ENV["SUPERADMIN_EMAILS"]
    ENV["SUPERADMIN_EMAILS"] = " Jefe@Example.com ,otro@example.com"
    @boss = create_user(email: "jefe@example.com", username: "jefe")
    @admin = User.create!(email: "admin@example.com", username: "admin", admin: true)
    @rafa = create_user
    @ana = User.create!(email: "ana@example.com", username: "ana", comments_enabled: true, locale: "en")
    @cafe = create_cafe(name: "Café X")
    @checkin = Checkin.create!(user: @ana, cafe: @cafe, rating: 4.5, drink: "Latte")
    @comment = Comment.create!(checkin: @checkin, user: @rafa, body: "¡Rico!")
    Repost.create!(user: @rafa, checkin: @checkin)
    Like.create!(user: @rafa, checkin: @checkin)
    @headers = sign_in(@boss)
  end

  teardown { ENV["SUPERADMIN_EMAILS"] = @old_env }

  PATHS = [
    [ :get, "/v1/superadmin/overview" ], [ :get, "/v1/superadmin/users" ], [ :get, "/v1/superadmin/sessions" ],
    [ :get, "/v1/superadmin/users/1" ], [ :post, "/v1/superadmin/push_test" ], [ :post, "/v1/superadmin/users/1/admin" ],
    [ :delete, "/v1/superadmin/users/1/admin" ], [ :delete, "/v1/superadmin/sessions/1" ], [ :delete, "/v1/superadmin/comments/1" ]
  ].freeze

  test "404 (no 403) sin sesión, para usuarios normales y para admins" do
    [ {}, sign_in(@rafa), sign_in(@admin) ].each do |headers|
      PATHS.each do |verb, path|
        send(verb, path, headers: headers, as: :json)
        assert_response :not_found, "#{verb} #{path}"
      end
    end
    assert Comment.exists?(@comment.id)
  end

  test "me: superadmin y admin salen del env (sin distinguir mayúsculas)" do
    get "/v1/me", headers: @headers
    assert_equal true, response.parsed_body["superadmin"]
    assert_equal true, response.parsed_body["admin"]
    get "/v1/admin/summary", headers: @headers
    assert_response :ok, "superadmin también es admin"

    get "/v1/me", headers: sign_in(@admin)
    assert_equal false, response.parsed_body["superadmin"]
  end

  test "overview: totales, series por día y tops" do
    Device.create!(user: @rafa, token: "t1", platform: "ios")
    PushDelivery.create!(user: @rafa, platform: "ios", status: "sent")
    travel_to(3.days.ago) { create_user(email: "old@example.com", username: "viejo") }

    get "/v1/superadmin/overview", params: { days: 7 }, headers: @headers
    assert_response :ok
    body = response.parsed_body
    totals = body["totals"]
    assert_equal 5, totals["users"]
    assert_equal 1, totals["checkins"]
    assert_equal 1, totals["comments"]
    assert_equal 1, totals["reposts"]
    assert_equal 1, totals["likes"]
    assert_equal({ "ios" => 1, "android" => 0 }, totals["devices"])
    assert_equal({ "sent" => 1, "failed" => 0, "skipped" => 0 }, totals["push_24h"])
    assert_equal 1, totals["active_7d"]

    series = body["series"]
    assert_equal 7, series.size
    assert_equal Time.current.to_date.iso8601, series.last["date"]
    assert_equal %w[active_users checkins comments conversations date likes messages places_added reposts signups stories story_views], series.last.keys.sort
    assert_equal 1, series.last["checkins"]
    assert_equal 4, series.last["signups"]
    assert_equal 1, series[-4]["signups"]
    assert series.last["active_users"] >= 2
    assert_equal [ { "city_name" => "Tijuana", "country_code" => "MX", "checkins" => 1 } ], body["top_cities"]
    assert_equal "Café X", body["top_places"].first["name"]
    assert_equal "ana", body["top_users"].first["username"]
  end

  test "tablas: todos los campos sin token_digest; q, sort y paginado" do
    get "/v1/superadmin/users", params: { q: "ANA" }, headers: @headers
    assert_response :ok
    user = response.parsed_body["items"].sole
    assert_equal "ana@example.com", user["email"]
    assert_equal "en", user["locale"]
    assert_equal true, user["comments_enabled"]
    assert user.key?("last_seen")
    assert_equal({ "ios" => 0, "android" => 0 }, user["devices"])

    get "/v1/superadmin/sessions", headers: @headers
    session = response.parsed_body["items"].first
    assert_not session.key?("token_digest")
    assert_not_includes response.body, Session.first.token_digest
    assert session["user"]["email"]

    %w[checkins comments reposts likes follows cafes drinks claims reports admin_actions devices push_deliveries notifications].each do |table|
      get "/v1/superadmin/#{table}", headers: @headers
      assert_response :ok, table
      assert response.parsed_body.key?("items"), table
    end
    get "/v1/superadmin/login_codes", headers: @headers
    assert_response :not_found

    55.times { |i| create_user(email: "u#{i}@example.com", username: "user_#{i}") }
    get "/v1/superadmin/users", headers: @headers
    page1 = response.parsed_body
    assert_equal 50, page1["items"].size
    get "/v1/superadmin/users", params: { before: page1["next_before"] }, headers: @headers
    assert_equal 9, response.parsed_body["items"].size

    get "/v1/superadmin/users", params: { sort: "checkins" }, headers: @headers
    body = response.parsed_body
    assert_equal "ana", body["items"].first["username"]
    assert_equal "o50", body["next_before"]
    get "/v1/superadmin/users", params: { sort: "checkins", before: "o50" }, headers: @headers
    assert_equal 9, response.parsed_body["items"].size
    assert_nil response.parsed_body["next_before"]
  end

  test "detalle de usuario" do
    Device.create!(user: @rafa, token: "secret-token-123456", platform: "android")
    Report.create!(reporter: @ana, target: @comment, reason: "spam")
    sign_in(@rafa)
    get "/v1/superadmin/users/#{@rafa.id}", headers: @headers
    assert_response :ok
    body = response.parsed_body
    assert_equal "rafa@example.com", body["user"]["email"]
    assert_equal "secret-token…", body["devices"].first["token"]
    assert_equal 1, body["sessions"].size
    assert_not body["sessions"].first.key?("token_digest")
    assert_equal [ "¡Rico!" ], body["comments"].map { _1["body"] }
    assert_equal 1, body["reports_received"].size
    assert_not_includes response.body, "secret-token-123456"
  end

  test "acciones: dar/quitar admin, cerrar sesión, borrar comentario, push de prueba; todo en la bitácora" do
    post "/v1/superadmin/users/#{@rafa.id}/admin", headers: @headers
    assert_response :ok
    assert @rafa.reload[:admin]
    delete "/v1/superadmin/users/#{@rafa.id}/admin", headers: @headers
    assert_not @rafa.reload[:admin]
    delete "/v1/superadmin/users/#{@boss.id}/admin", headers: @headers
    assert_response :unprocessable_entity

    rafa_headers = sign_in(@rafa)
    session = @rafa.sessions.last
    delete "/v1/superadmin/sessions/#{session.id}", headers: @headers
    assert_response :no_content
    get "/v1/me", headers: rafa_headers
    assert_response :unauthorized

    delete "/v1/superadmin/comments/#{@comment.id}", headers: @headers
    assert_response :no_content
    assert_equal 0, @checkin.reload.comments_count

    Device.create!(user: @ana, token: "ana-ios", platform: "ios")
    post "/v1/superadmin/push_test", params: { user_id: @ana.id }, headers: @headers, as: :json
    assert_response :ok
    assert_equal({ "devices" => 1, "results" => [ { "device_id" => Device.last.id, "platform" => "ios", "status" => "skipped", "error" => "not_configured" } ] },
      response.parsed_body)

    assert_equal %w[grant_admin revoke_admin delete_session delete_comment push_test], AdminAction.order(:id).pluck(:action)
  end
end
