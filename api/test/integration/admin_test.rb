require "test_helper"

class AdminTest < ActionDispatch::IntegrationTest
  setup do
    @admin = User.create!(email: "boss@example.com", username: "boss", admin: true)
    @rafa = create_user
    @ana = create_user(email: "ana@example.com", username: "ana")
    @cafe = create_cafe
    @checkin = Checkin.create!(user: @ana, cafe: @cafe, rating: 1, drink: "Latte", note: "Feo")
    Checkin.create!(user: @rafa, cafe: @cafe, rating: 5, drink: "Latte")
    @headers = sign_in(@admin)
  end

  def with_env(vars)
    old = vars.keys.to_h { [ _1, ENV[_1] ] }
    vars.each { |k, v| ENV[k] = v }
    yield
  ensure
    old.each { |k, v| ENV[k] = v }
  end

  # Acceso

  test "todo el panel pide sesión y admin" do
    get "/v1/admin/summary"
    assert_response :unauthorized

    rafa = sign_in(@rafa)
    [
      [ :get, "/v1/admin/summary" ], [ :get, "/v1/admin/reports" ], [ :get, "/v1/admin/users" ],
      [ :get, "/v1/admin/claims" ], [ :delete, "/v1/admin/checkins/#{@checkin.id}" ],
      [ :delete, "/v1/admin/cafes/#{@cafe.id}" ], [ :patch, "/v1/admin/cafes/#{@cafe.id}" ],
      [ :post, "/v1/admin/users/ana/ban" ], [ :delete, "/v1/admin/users/ana" ]
    ].each do |verb, path|
      send(verb, path, headers: rafa, as: :json)
      assert_response :forbidden, path
      assert_equal "Solo administradores", response.parsed_body["error"]
    end
    assert Checkin.exists?(@checkin.id)
    assert Cafe.exists?(@cafe.id)
    refute @ana.reload.banned?
  end

  test "ADMIN_EMAILS vuelve admin al entrar y en /me, y sacarlo no quita el admin" do
    with_env("ADMIN_EMAILS" => " otro@example.com, RAFA@example.com ") do
      headers = sign_in(@rafa)
      get "/v1/me", headers: headers
      assert_equal true, response.parsed_body["admin"]
      assert @rafa.reload.admin?

      _record, code = LoginCode.issue!("otro@example.com")
      post "/v1/auth/verify", params: { email: "otro@example.com", code: code }, as: :json
      assert_response :created
      assert_equal true, response.parsed_body.dig("user", "admin")
    end

    with_env("ADMIN_EMAILS" => nil) do
      get "/v1/me", headers: sign_in(@rafa)
      assert_equal true, response.parsed_body["admin"]
      get "/v1/me", headers: sign_in(@ana)
      assert_equal false, response.parsed_body["admin"]
    end
    get "/v1/users/rafa"
    refute response.parsed_body.key?("admin")
  end

  test "resumen" do
    Report.create!(reporter: @rafa, target: @checkin, reason: "spam")
    CafeClaim.create!(cafe: @cafe, user: @rafa, role: "dueño")
    get "/v1/admin/summary", headers: @headers
    assert_response :success
    body = response.parsed_body
    assert_equal 1, body["open_reports"]
    assert_equal 1, body["pending_claims"]
    assert_equal 3, body["users"]
    assert_equal 1, body["cafes"]
    assert_equal 2, body["checkins"]
    assert_equal 2, body["checkins_today"]
  end

  # Reportes

  test "lista reportes abiertos con su target y cuántos tiene" do
    Report.create!(reporter: @rafa, target: @checkin, reason: "spam")
    Report.create!(reporter: @admin, target: @checkin, reason: "ofensivo", details: "grosero")
    Report.create!(reporter: @rafa, target: @ana, reason: "otro")
    get "/v1/admin/reports", headers: @headers
    assert_response :success
    items = response.parsed_body["items"]
    assert_equal 3, items.size
    assert_equal "user", items[0]["target_type"]
    assert_equal "ana@example.com", items[0]["target"]["email"]
    assert_equal 1, items[0]["reports_count"]
    assert_equal "checkin", items[1]["target_type"]
    assert_equal @checkin.id, items[1]["target"]["id"]
    assert_equal 2, items[1]["reports_count"]
    assert_equal "boss", items[1]["reporter"]["username"]
    assert_nil response.parsed_body["next_before"]

    get "/v1/admin/reports?status=reviewed", headers: @headers
    assert_empty response.parsed_body["items"]
  end

  test "descartar marca revisados todos los reportes del mismo target" do
    first = Report.create!(reporter: @rafa, target: @checkin, reason: "spam")
    Report.create!(reporter: @admin, target: @checkin, reason: "spam")
    other = Report.create!(reporter: @rafa, target: @ana, reason: "spam")
    post "/v1/admin/reports/#{first.id}/review", params: { action: "dismiss" }, headers: @headers, as: :json
    assert_response :success
    assert_equal({ "ok" => true }, response.parsed_body)
    assert_equal 2, Report.where.not(reviewed_at: nil).count
    assert_nil other.reload.reviewed_at
    assert Checkin.exists?(@checkin.id)
    assert_equal "review_report", AdminAction.last.action
    assert_equal "dismiss", AdminAction.last.details["review"]

    post "/v1/admin/reports/#{first.id}/review", params: { action: "nuke" }, headers: @headers, as: :json
    assert_response :unprocessable_entity
  end

  test "remove borra el check-in y el reporte queda revisado con target null" do
    report = Report.create!(reporter: @rafa, target: @checkin, reason: "ofensivo")
    post "/v1/admin/reports/#{report.id}/review", params: { action: "remove" }, headers: @headers, as: :json
    assert_response :success
    refute Checkin.exists?(@checkin.id)
    assert report.reload.reviewed_at
    assert_equal 1, @cafe.reload.checkins_count
    assert_equal %w[review_report delete_checkin], AdminAction.order(:id).pluck(:action)

    get "/v1/admin/reports?status=reviewed", headers: @headers
    item = response.parsed_body["items"].first
    assert_equal report.id, item["id"]
    assert_nil item["target"]
  end

  test "ban desde un reporte suspende al autor; remove sobre un usuario también" do
    report = Report.create!(reporter: @rafa, target: @checkin, reason: "spam")
    post "/v1/admin/reports/#{report.id}/review", params: { action: "ban" }, headers: @headers, as: :json
    assert_response :success
    assert @ana.reload.banned?
    assert Checkin.exists?(@checkin.id), "banear no borra, solo oculta"

    pepe = create_user(email: "pepe@example.com", username: "pepe")
    report = Report.create!(reporter: @rafa, target: pepe, reason: "spam")
    post "/v1/admin/reports/#{report.id}/review", params: { action: "remove" }, headers: @headers, as: :json
    assert_response :success
    assert pepe.reload.banned?
  end

  # Ban

  test "banear: no entra, se borran sus sesiones, su contenido desaparece y se recalculan los promedios" do
    ana_headers = sign_in(@ana)
    Follow.create!(follower: @rafa, followed: @ana)
    Notification.create!(recipient: @rafa, actor: @ana, kind: "follow")
    assert_equal 3.0, @cafe.reload.rating_avg.to_f

    post "/v1/admin/users/ana/ban", headers: @headers, as: :json
    assert_response :success
    assert @ana.reload.banned?
    assert_equal 0, @ana.sessions.count
    assert_equal "ban_user", AdminAction.last.action
    assert_equal @ana.id, AdminAction.last.target_id

    get "/v1/me", headers: ana_headers
    assert_response :unauthorized
    _record, code = LoginCode.issue!("ana@example.com")
    post "/v1/auth/verify", params: { email: "ana@example.com", code: code }, as: :json
    assert_response :forbidden
    assert_equal "Tu cuenta fue suspendida", response.parsed_body["error"]
    assert_equal 0, @ana.sessions.count

    @cafe.reload
    assert_equal 1, @cafe.checkins_count
    assert_equal 5.0, @cafe.rating_avg.to_f
    assert_equal 1, @cafe.drinks.find_by!(normalized_name: "latte").checkins_count

    rafa = sign_in(@rafa)
    get "/v1/feed"
    assert_equal [ @rafa.id ], response.parsed_body["items"].map { _1["user"]["id"] }
    get "/v1/cafes/#{@cafe.id}/checkins", headers: rafa
    assert_equal [ @rafa.id ], response.parsed_body["items"].map { _1["user"]["id"] }
    get "/v1/users/ana"
    assert_response :not_found
    get "/v1/users/search?q=ana", headers: rafa
    assert_empty response.parsed_body["items"]
    get "/v1/users/rafa/following", headers: rafa
    assert_empty response.parsed_body["items"]
    get "/v1/notifications", headers: rafa
    assert_empty response.parsed_body["items"]

    get "/v1/users/ana", headers: @headers
    assert_response :success, "el admin sí ve el perfil"

    delete "/v1/admin/users/ana/ban", headers: @headers, as: :json
    assert_response :success
    refute @ana.reload.banned?
    assert_equal 2, @cafe.reload.checkins_count
    assert_equal "unban_user", AdminAction.last.action
    get "/v1/users/ana"
    assert_response :success
  end

  test "no puedes banearte ni banear o borrar a otro admin" do
    other = User.create!(email: "otro@example.com", username: "otro", admin: true)
    post "/v1/admin/users/boss/ban", headers: @headers, as: :json
    assert_response :unprocessable_entity
    post "/v1/admin/users/otro/ban", headers: @headers, as: :json
    assert_response :unprocessable_entity
    delete "/v1/admin/users/otro", headers: @headers, as: :json
    assert_response :unprocessable_entity
    delete "/v1/admin/users/boss", headers: @headers, as: :json
    assert_response :unprocessable_entity
    refute other.reload.banned?
    refute @admin.reload.banned?
    assert_equal 0, AdminAction.count
  end

  # Borrar

  test "borrar check-in ajeno: por el panel y por DELETE /v1/checkins/:id" do
    Like.create!(user: @rafa, checkin: @checkin)
    delete "/v1/admin/checkins/#{@checkin.id}", headers: @headers
    assert_response :no_content
    refute Checkin.exists?(@checkin.id)
    assert_equal 0, Like.count
    assert_equal 0, @ana.reload.checkins_count
    assert_equal 5.0, @cafe.reload.rating_avg.to_f
    action = AdminAction.last
    assert_equal [ "delete_checkin", "Checkin", @checkin.id, @ana.id ], [ action.action, action.target_type, action.target_id, action.details["user_id"] ]

    other = Checkin.create!(user: @ana, cafe: @cafe, rating: 3, drink: "Mocha")
    delete "/v1/checkins/#{other.id}", headers: sign_in(@rafa)
    assert_response :not_found
    delete "/v1/checkins/#{other.id}", headers: @headers
    assert_response :no_content
    refute Checkin.exists?(other.id)
    assert_equal 2, AdminAction.where(action: "delete_checkin").count
  end

  test "borrar un lugar con todo lo suyo y recalcular usuarios" do
    Favorite.create!(user: @rafa, favoritable: @cafe)
    CafeClaim.create!(cafe: @cafe, user: @rafa, role: "gerente")
    otro = create_cafe(name: "Otro", place_id: "place_otro")
    Checkin.create!(user: @rafa, cafe: otro, rating: 4)
    assert_equal 2, @rafa.reload.checkins_count

    delete "/v1/admin/cafes/#{@cafe.id}", headers: @headers
    assert_response :no_content
    refute Cafe.exists?(@cafe.id)
    assert_equal 1, Checkin.count
    assert_equal 0, Drink.where(cafe_id: @cafe.id).count
    assert_equal 0, Favorite.count
    assert_equal 0, CafeClaim.count
    assert_equal 1, @rafa.reload.checkins_count
    assert_equal 1, @rafa.cafes_count
    assert_equal 0, @ana.reload.checkins_count
    assert_equal "delete_cafe", AdminAction.last.action
    assert_equal "Tostador Norte", AdminAction.last.details["name"]
  end

  test "editar un lugar" do
    patch "/v1/admin/cafes/#{@cafe.id}", params: { name: "Tostador Sur", kind: "beer", lat: 32.6, lng: -117.1, address: "Calle 1" }, headers: @headers, as: :json
    assert_response :success
    assert_equal "Tostador Sur", response.parsed_body["name"]
    assert_equal "beer", response.parsed_body["kind"]
    assert_equal 32.6, @cafe.reload.lat.to_f
    assert_equal "update_cafe", AdminAction.last.action
    assert_equal [ "Tostador Norte", "Tostador Sur" ], AdminAction.last.details["changes"]["name"]

    patch "/v1/admin/cafes/#{@cafe.id}", params: { kind: "tea" }, headers: @headers, as: :json
    assert_response :unprocessable_entity
  end

  test "borrar un usuario como Eliminar mi cuenta" do
    delete "/v1/admin/users/ana", headers: @headers
    assert_response :no_content
    refute User.exists?(@ana.id)
    assert_equal 1, @cafe.reload.checkins_count
    assert_equal "delete_user", AdminAction.last.action
    assert_equal "ana@example.com", AdminAction.last.details["email"]
  end

  test "lista y busca usuarios con email, admin y banned_at" do
    @ana.ban!
    get "/v1/admin/users", headers: @headers
    assert_response :success
    items = response.parsed_body["items"]
    assert_equal %w[ana rafa boss], items.map { _1["username"] }
    assert_equal "ana@example.com", items[0]["email"]
    assert items[0]["banned_at"]
    assert_equal true, items[2]["admin"]
    assert items[0]["created_at"]

    get "/v1/admin/users?q=BOSS@EXAMPLE", headers: @headers
    assert_equal %w[boss], response.parsed_body["items"].map { _1["username"] }
    get "/v1/admin/users?q=@ana", headers: @headers
    assert_equal %w[ana], response.parsed_body["items"].map { _1["username"] }
  end
end
