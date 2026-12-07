require "test_helper"

# Cuenta privada (v10): quién ve qué en cada endpoint, solicitudes de seguimiento y cambio a pública.
class PrivateAccountsTest < ActionDispatch::IntegrationTest
  include ActiveJob::TestHelper

  PNG = Base64.decode64("iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==")
  TJ = { lat: 32.51, lng: -117.03 }.freeze

  setup do
    @pri = create_user(email: "pri@example.com", username: "pri")
    @fan = create_user(email: "fan@example.com", username: "fan")
    @extra = create_user(email: "extra@example.com", username: "extra")
    @admin = User.create!(email: "boss@example.com", username: "boss", admin: true)
    @pub = create_user(email: "pub@example.com", username: "pub")
    Follow.create!(follower: @fan, followed: @pri)
    @pri.update!(private: true)

    @cafe = create_cafe
    @checkin = Checkin.create!(user: @pri, cafe: @cafe, rating: 5, drink: "Latte", photo: png)
    @pub_checkin = Checkin.create!(user: @pub, cafe: @cafe, rating: 3, drink: "Té")

    @pri_h = sign_in(@pri)
    @fan_h = sign_in(@fan)
    @extra_h = sign_in(@extra)
    @admin_h = sign_in(@admin)
    @pub_h = sign_in(@pub)
  end

  def png(name = "foto.png")
    { io: StringIO.new(PNG), filename: name, content_type: "image/png" }
  end

  def blob
    ActiveStorage::Blob.create_and_upload!(io: StringIO.new("fake"), filename: "foto.jpg", content_type: "image/jpeg")
  end

  def ids(body = response.parsed_body)
    body["items"].map { _1["id"] }
  end

  def assert_private_account
    assert_response :forbidden
    assert_equal "private_account", response.parsed_body["code"]
    assert_equal "Esta cuenta es privada", response.parsed_body["error"]
  end

  # --- Perfil ---

  test "GET /v1/users/:username siempre 200 con private, locked y follow_status" do
    get "/v1/users/pri"
    assert_response :ok
    body = response.parsed_body
    assert_equal [ true, true ], [ body["private"], body["locked"] ]
    assert_nil body["follow_status"], "sin sesión no hay follow_status"
    assert_equal 1, body["checkins_count"], "los números sí se ven"
    assert_equal 1, body["followers_count"]

    get "/v1/users/pri", headers: @extra_h
    assert_equal [ true, "none", false ], response.parsed_body.values_at("locked", "follow_status", "following")

    { @fan_h => "following", @pri_h => nil, @admin_h => "none" }.each do |headers, status|
      get "/v1/users/pri", headers: headers
      assert_response :ok
      assert_equal false, response.parsed_body["locked"]
      status ? assert_equal(status, response.parsed_body["follow_status"]) : assert_nil(response.parsed_body["follow_status"])
    end

    get "/v1/users/pub", headers: @extra_h
    assert_equal [ false, false, "none" ], response.parsed_body.values_at("private", "locked", "follow_status")
  end

  test "GET /v1/me trae private y pending_follow_requests" do
    get "/v1/me", headers: @pri_h
    assert_equal [ true, 0 ], response.parsed_body.values_at("private", "pending_follow_requests")
    FollowRequest.create!(requester: @extra, target: @pri)
    get "/v1/me", headers: @pri_h
    assert_equal 1, response.parsed_body["pending_follow_requests"]
  end

  test "checkins, stories, highlights, followers y following: 403 si no la puedes ver" do
    Story.create!(user: @pri, media_type: "photo", media: blob.signed_id).then do |story|
      Highlight.create_for!(@pri, title: "Cafés", story_ids: [ story.id ])
    end
    paths = %w[checkins stories highlights followers following].map { "/v1/users/pri/#{_1}" } + [ "/v1/users/pri/checkins?before=999999" ]

    paths.each do |path|
      get path, headers: @extra_h
      assert_private_account
    end
    get "/v1/users/pri/checkins"
    assert_private_account

    [ @fan_h, @pri_h, @admin_h ].each do |headers|
      paths.each do |path|
        get path, headers: headers
        assert_response :ok, path
      end
    end
    get "/v1/users/pri/checkins", headers: @fan_h
    assert_equal [ @checkin.id ], ids
    get "/v1/users/pri/stories", headers: @fan_h
    assert_equal 1, response.parsed_body["items"].size
    get "/v1/users/pri/highlights", headers: @fan_h
    assert_equal 1, response.parsed_body["items"].size
    get "/v1/users/pri/followers", headers: @fan_h
    assert_equal [ "fan" ], response.parsed_body["items"].map { _1["username"] }
  end

  test "en inglés el error de cuenta privada también se traduce" do
    @extra.update!(locale: "en")
    get "/v1/users/pri/checkins", headers: @extra_h
    assert_response :forbidden
    assert_equal [ "This account is private", "private_account" ], response.parsed_body.values_at("error", "code")
  end

  # --- Check-in y acciones sobre él ---

  test "GET /v1/checkins/:id: 404 para quien no la sigue; 200 para seguidores, ella y admins" do
    get "/v1/checkins/#{@checkin.id}"
    assert_response :not_found
    get "/v1/checkins/#{@checkin.id}", headers: @extra_h
    assert_response :not_found
    [ @fan_h, @pri_h, @admin_h ].each do |headers|
      get "/v1/checkins/#{@checkin.id}", headers: headers
      assert_response :ok
    end
  end

  test "comentar, dar like, ver likes, repostear y compartir algo que no puedes ver → 404" do
    Conversation.direct_between!(@extra, @pub)
    [
      [ :get, "/v1/checkins/#{@checkin.id}/comments" ],
      [ :post, "/v1/checkins/#{@checkin.id}/comments", { body: "hola" } ],
      [ :post, "/v1/checkins/#{@checkin.id}/like" ],
      [ :get, "/v1/checkins/#{@checkin.id}/likes" ],
      [ :post, "/v1/checkins/#{@checkin.id}/repost" ],
      [ :post, "/v1/checkins/#{@checkin.id}/share", { user_ids: [ @pub.id ] } ]
    ].each do |verb, path, params|
      send(verb, path, params: params || {}, headers: @extra_h, as: :json)
      assert_response :not_found, "#{verb} #{path}"
    end
    get "/v1/checkins/#{@checkin.id}/comments"
    assert_response :not_found
    assert_equal 0, @checkin.reload.likes_count + @checkin.comments_count + @checkin.reposts_count

    post "/v1/checkins/#{@checkin.id}/comments", params: { body: "rico" }, headers: @fan_h, as: :json
    assert_response :created
    post "/v1/checkins/#{@checkin.id}/like", headers: @fan_h
    assert_response :ok
    post "/v1/checkins/#{@checkin.id}/repost", headers: @fan_h
    assert_response :ok
    get "/v1/checkins/#{@checkin.id}/likes", headers: @fan_h
    assert_equal [ "fan" ], response.parsed_body["items"].map { _1["username"] }
    get "/v1/checkins/#{@checkin.id}/comments", headers: @admin_h
    assert_response :ok
  end

  test "los comentarios de una cuenta privada en posts ajenos sí se ven" do
    Comment.create!(user: @pri, checkin: @pub_checkin, body: "Buen té")
    get "/v1/checkins/#{@pub_checkin.id}/comments", headers: @extra_h
    assert_equal [ "pri" ], response.parsed_body["items"].map { _1["user"]["username"] }
  end

  # --- Feeds, lugar, búsqueda ---

  test "feeds y ficha del lugar excluyen sus check-ins para quien no la sigue; promedio y conteo los incluyen" do
    feeds = [
      { scope: "for_you", **TJ }, { scope: "city" }, { scope: "nearby", **TJ }
    ]
    feeds.each do |params|
      get "/v1/feed", params: params, headers: @extra_h
      assert_equal [ @pub_checkin.id ], ids, params[:scope]
      get "/v1/feed", params: params
      assert_equal [ @pub_checkin.id ], ids, "#{params[:scope]} sin sesión"
      get "/v1/feed", params: params, headers: @fan_h
      assert_includes ids, @checkin.id, params[:scope]
    end
    get "/v1/feed", params: { scope: "for_you", **TJ }, headers: @admin_h
    assert_includes ids, @checkin.id

    get "/v1/cafes/#{@cafe.id}/checkins", headers: @extra_h
    assert_equal [ @pub_checkin.id ], ids
    get "/v1/cafes/#{@cafe.id}/checkins", headers: @fan_h
    assert_equal [ @pub_checkin.id, @checkin.id ], ids

    get "/v1/cafes/#{@cafe.id}", headers: @extra_h
    assert_equal [ 2, 4.0 ], response.parsed_body.values_at("checkins_count", "rating_avg")
    assert_nil response.parsed_body["photo_url"], "la portada no usa fotos de cuentas privadas"
    get "/v1/cafes/top", params: TJ
    item = response.parsed_body["items"].sole
    assert_equal [ 2, 4.0 ], item.values_at("checkins_count", "rating_avg")
    assert_nil item["photo_url"]

    Checkin.create!(user: @pub, cafe: @cafe, rating: 4, drink: "Mocha", photo: png("pub.png"))
    get "/v1/cafes/#{@cafe.id}"
    assert_match "pub.png", response.parsed_body["photo_url"]
  end

  test "el feed de amigos (follow mutuo) sí la muestra" do
    Follow.create!(follower: @pri, followed: @fan)
    get "/v1/feed", params: { scope: "friends" }, headers: @fan_h
    assert_includes ids, @checkin.id
  end

  test "búsqueda de personas y sugerencias sí la muestran (con private)" do
    get "/v1/users/search", params: { q: "pri" }, headers: @extra_h
    item = response.parsed_body["items"].sole
    assert_equal [ "pri", true, "none" ], item.values_at("username", "private", "follow_status")

    get "/v1/suggestions", headers: @extra_h
    assert_includes response.parsed_body["items"].map { _1["user"]["username"] }, "pri"
  end

  # --- Reposts ---

  test "reposts de sus posts que hicieron otros: solo los ven sus seguidores" do
    Follow.create!(follower: @extra, followed: @pub)
    Repost.create!(user: @pub, checkin: @checkin) # pub la seguía cuando era pública
    get "/v1/users/pub/checkins", headers: @extra_h
    assert_equal [ @pub_checkin.id ], ids
    get "/v1/feed", params: { scope: "for_you", **TJ }, headers: @extra_h
    assert_not_includes ids, @checkin.id

    get "/v1/users/pub/checkins", headers: @fan_h
    assert_includes ids, @checkin.id
  end

  test "los reposts que hizo una cuenta privada solo los ven sus seguidores" do
    Repost.create!(user: @pri, checkin: @pub_checkin)
    get "/v1/users/pri/checkins", headers: @extra_h
    assert_response :forbidden
    get "/v1/users/pri/checkins", headers: @fan_h
    assert_equal [ "r", "c" ], response.parsed_body["items"].map { _1["feed_id"][0] }

    reposter = -> { response.parsed_body["items"].find { _1["id"] == @pub_checkin.id }["reposted_by"] }
    get "/v1/feed", params: { scope: "for_you", **TJ }, headers: @extra_h
    assert_nil reposter.(), "sin seguirla, su repost no sale (el post sale solo por cercanía)"
    Follow.create!(follower: @extra, followed: @pri)
    get "/v1/feed", params: { scope: "for_you", **TJ }, headers: @extra_h
    assert_equal "pri", reposter.()["username"]
  end

  # --- Chat ---

  test "mensaje checkin: null con checkin_unavailable si quien lo ve no puede ver el post" do
    post "/v1/checkins/#{@checkin.id}/share", params: { user_ids: [ @extra.id ] }, headers: @fan_h, as: :json
    assert_response :created
    conversation_id = response.parsed_body["conversation_ids"].sole

    get "/v1/conversations/#{conversation_id}/messages", headers: @extra_h
    message = response.parsed_body["items"].sole
    assert_nil message["checkin"]
    assert_equal true, message["checkin_unavailable"]
    get "/v1/conversations", params: { folder: "strangers" }, headers: @extra_h
    assert_equal true, response.parsed_body["items"].sole["last_message"]["checkin_unavailable"]

    get "/v1/conversations/#{conversation_id}/messages", headers: @fan_h
    message = response.parsed_body["items"].sole
    assert_equal @checkin.id, message["checkin"]["id"]
    assert_equal false, message["checkin_unavailable"]

    post "/v1/conversations/#{conversation_id}/messages", params: { body: "hola" }, headers: @fan_h, as: :json
    assert_equal false, response.parsed_body["checkin_unavailable"], "los mensajes que no son checkin traen false"
  end

  # --- Stories y destacadas ---

  test "stories: el rail, ver y responder solo para seguidores" do
    story = Story.create!(user: @pri, media_type: "photo", media: blob.signed_id, cafe: @cafe)
    highlight = Highlight.create_for!(@pri, title: "Cafés", story_ids: [ story.id ])

    get "/v1/stories", params: TJ, headers: @extra_h
    assert_not_includes response.parsed_body["items"].map { _1["user"]["username"] }, "pri"
    get "/v1/stories/#{story.id}", headers: @extra_h
    assert_response :not_found
    post "/v1/stories/#{story.id}/view", headers: @extra_h
    assert_response :not_found
    post "/v1/stories/#{story.id}/reply", params: { body: "hola" }, headers: @extra_h, as: :json
    assert_response :not_found
    get "/v1/highlights/#{highlight.id}", headers: @extra_h
    assert_response :not_found

    get "/v1/stories", headers: @fan_h
    assert_includes response.parsed_body["items"].map { _1["user"]["username"] }, "pri"
    get "/v1/stories/#{story.id}", headers: @fan_h
    assert_response :ok
    get "/v1/highlights/#{highlight.id}", headers: @fan_h
    assert_response :ok
  end

  # --- Solicitudes de seguimiento ---

  test "seguir a una pública sigue directo con status following" do
    post "/v1/users/pub/follow", headers: @extra_h
    assert_response :created
    assert_equal [ "following", "following", true ], response.parsed_body.values_at("status", "follow_status", "following")
    delete "/v1/users/pub/follow", headers: @extra_h
    assert_equal [ "none", false ], response.parsed_body.values_at("status", "following")
  end

  test "ciclo de una solicitud: pedir, cancelar, volver a pedir y aprobar" do
    post "/v1/users/pri/follow", headers: @extra_h
    assert_response :created
    body = response.parsed_body
    assert_equal [ "requested", "requested", false ], body.values_at("status", "follow_status", "following")
    assert_equal "pri", body["username"], "misma forma de siempre (user json)"
    assert_not @extra.following?(@pri)
    notification = Notification.find_by!(recipient: @pri, actor: @extra, kind: "follow_request")

    post "/v1/users/pri/follow", headers: @extra_h
    assert_equal "requested", response.parsed_body["status"], "idempotente"
    assert_equal 1, FollowRequest.count

    get "/v1/notifications", headers: @pri_h
    item = response.parsed_body["items"].find { _1["kind"] == "follow_request" }
    request = FollowRequest.sole
    assert_equal [ notification.id, request.id, "extra" ], [ item["id"], item["follow_request_id"], item["actor"]["username"] ]

    get "/v1/me/follow_requests", headers: @pri_h
    assert_response :ok
    row = response.parsed_body["items"].sole
    assert_equal [ request.id, "extra" ], [ row["id"], row["user"]["username"] ]
    assert row["created_at"]
    assert_nil response.parsed_body["next_before"]

    delete "/v1/users/pri/follow", headers: @extra_h
    assert_equal [ "none", "none" ], response.parsed_body.values_at("status", "follow_status")
    assert_equal 0, FollowRequest.count
    assert_not Notification.exists?(notification.id), "cancelar borra el aviso"

    post "/v1/users/pri/follow", headers: @extra_h
    request = FollowRequest.sole
    post "/v1/me/follow_requests/#{request.id}/approve", headers: @extra_h
    assert_response :not_found, "solo la cuenta pedida aprueba"

    post "/v1/me/follow_requests/#{request.id}/approve", headers: @pri_h
    assert_response :ok
    assert_equal [ true, "extra" ], [ response.parsed_body["ok"], response.parsed_body["user"]["username"] ]
    assert @extra.following?(@pri)
    assert_equal 0, FollowRequest.count
    assert_not Notification.exists?(kind: "follow_request"), "el aviso se borra al aprobarse"
    assert_not Notification.exists?(recipient: @pri, actor: @extra, kind: "follow"), "ella aprobó: sin aviso follow"
    accepted = Notification.find_by!(recipient: @extra, actor: @pri, kind: "follow_accepted")

    get "/v1/notifications", headers: @extra_h
    assert_equal [ accepted.id, "follow_accepted" ], response.parsed_body["items"].first.values_at("id", "kind")
    get "/v1/users/pri", headers: @extra_h
    assert_equal [ false, "following" ], response.parsed_body.values_at("locked", "follow_status")
    get "/v1/users/pri/checkins", headers: @extra_h
    assert_response :ok
  end

  test "rechazar (POST decline o DELETE) borra sin avisar" do
    first = FollowRequest.create!(requester: @extra, target: @pri)
    second = FollowRequest.create!(requester: @pub, target: @pri)

    post "/v1/me/follow_requests/#{first.id}/decline", headers: @pri_h
    assert_equal({ "ok" => true }, response.parsed_body)
    delete "/v1/me/follow_requests/#{second.id}", headers: @pri_h
    assert_response :ok
    assert_equal 0, FollowRequest.count
    assert_equal 0, Notification.where(kind: %w[follow_request follow_accepted]).count
    assert_equal 0, Follow.where(followed: @pri).where.not(follower: @fan).count

    post "/v1/me/follow_requests/#{first.id}/decline", headers: @pri_h
    assert_response :not_found
  end

  test "lista de solicitudes: paginada, sin suspendidos y con sesión" do
    get "/v1/me/follow_requests"
    assert_response :unauthorized

    people = 31.times.map { |i| create_user(email: "p#{i}@example.com", username: "per#{i}") }
    people.each { FollowRequest.create!(requester: _1, target: @pri) }
    get "/v1/me/follow_requests", headers: @pri_h
    body = response.parsed_body
    assert_equal 30, body["items"].size
    assert_equal "per30", body["items"].first["user"]["username"]
    get "/v1/me/follow_requests", params: { before: body["next_before"] }, headers: @pri_h
    assert_equal [ "per0" ], response.parsed_body["items"].map { _1["user"]["username"] }
    assert_nil response.parsed_body["next_before"]

    people.last.ban!
    get "/v1/me", headers: @pri_h
    assert_equal 30, response.parsed_body["pending_follow_requests"]
  end

  test "no se puede pedir seguir con bloqueo de por medio ni a uno mismo" do
    Block.create!(blocker: @pri, blocked: @extra)
    post "/v1/users/pri/follow", headers: @extra_h
    assert_response :unprocessable_entity
    post "/v1/users/pri/follow", headers: @pri_h
    assert_response :unprocessable_entity
    assert_equal 0, FollowRequest.count
  end

  test "pasar a pública aprueba todas las solicitudes con un follow_accepted por persona" do
    FollowRequest.create!(requester: @extra, target: @pri)
    FollowRequest.create!(requester: @pub, target: @pri)

    patch "/v1/me", params: { private: "nope" }, headers: @pri_h, as: :json
    assert_response :unprocessable_entity
    assert @pri.reload.private?

    patch "/v1/me", params: { display_name: "Pri" }, headers: @pri_h, as: :json
    assert @pri.reload.private?, "no mandar private no lo cambia"

    patch "/v1/me", params: { private: false }, headers: @pri_h, as: :json
    assert_response :ok
    assert_equal [ false, 0 ], response.parsed_body.values_at("private", "pending_follow_requests")
    assert @extra.following?(@pri)
    assert @pub.following?(@pri)
    assert_equal 0, FollowRequest.count
    assert_equal 0, Notification.where(kind: %w[follow_request follow]).where(recipient: @pri).where.not(actor: @fan).count
    assert_equal [ @extra.id, @pub.id ].sort, Notification.where(kind: "follow_accepted").pluck(:recipient_id).sort

    patch "/v1/me", params: { private: true }, headers: @pri_h, as: :json
    assert_equal true, response.parsed_body["private"]
    assert @extra.following?(@pri), "volverse privada no saca a quien ya seguía"
  end

  test "bloquear borra las solicitudes pendientes en los dos sentidos" do
    @pub.update!(private: true)
    FollowRequest.create!(requester: @extra, target: @pri)
    FollowRequest.create!(requester: @pri, target: @pub)
    FollowRequest.create!(requester: @fan, target: @pub)

    post "/v1/users/extra/block", headers: @pri_h
    assert_response :created
    post "/v1/users/pri/block", headers: @pub_h
    assert_response :created
    assert_equal [ [ @fan.id, @pub.id ] ], FollowRequest.pluck(:requester_id, :target_id)
    assert_not Notification.exists?(kind: "follow_request", recipient: @pri)
  end

  test "push: follow_request y follow_accepted usan el setting follow_request" do
    Device.create!(user: @pri, token: "tok-pri", platform: "ios")
    Device.create!(user: @extra, token: "tok-extra", platform: "ios")
    assert_enqueued_jobs(1, only: PushJob) { FollowRequest.create!(requester: @extra, target: @pri) }
    assert_enqueued_jobs(1, only: PushJob) { FollowRequest.sole.approve! }

    @pri.update!(push_settings: { "follow_request" => false })
    @extra.update!(push_settings: { "follow_request" => false })
    Follow.where(follower: @extra).delete_all
    assert_no_enqueued_jobs(only: PushJob) { FollowRequest.create!(requester: @extra, target: @pri).approve! }

    request = FollowRequest.new(requester: @extra, target: @pri)
    I18n.with_locale(:es) do
      assert_equal "@extra quiere seguirte", NotificationCopy.body(Notification.new(kind: "follow_request", actor: @extra, recipient: @pri))
      assert_equal "@pri aceptó tu solicitud", NotificationCopy.body(Notification.new(kind: "follow_accepted", actor: @pri, recipient: @extra))
    end
    I18n.with_locale(:en) do
      assert_equal "@extra wants to follow you", NotificationCopy.body(Notification.new(kind: "follow_request", actor: request.requester, recipient: @pri))
      assert_equal "@pri accepted your follow request", NotificationCopy.body(Notification.new(kind: "follow_accepted", actor: @pri, recipient: @extra))
    end
    assert_equal({ type: "user", id: @extra.id, username: "extra" }, NotificationCopy.target(Notification.new(kind: "follow_request", actor: @extra)))
  end

  # --- Bloqueados ---

  test "GET /v1/me/blocks: lista paginada con blocked_at, sin suspendidos; desbloquear la saca" do
    get "/v1/me/blocks"
    assert_response :unauthorized

    get "/v1/me/blocks", headers: @extra_h
    assert_equal({ "items" => [], "next_before" => nil }, response.parsed_body)

    people = 31.times.map { |i| create_user(email: "b#{i}@example.com", username: "blk#{i}") }
    people.each { Block.create!(blocker: @extra, blocked: _1) }
    get "/v1/me/blocks", headers: @extra_h
    body = response.parsed_body
    assert_equal 30, body["items"].size
    first = body["items"].first
    assert_equal [ "blk30", true ], [ first["user"]["username"], first["user"]["blocked"] ]
    assert first["blocked_at"]
    get "/v1/me/blocks", params: { before: body["next_before"] }, headers: @extra_h
    assert_equal [ "blk0" ], response.parsed_body["items"].map { _1["user"]["username"] }

    people.last.ban!
    delete "/v1/users/blk29/block", headers: @extra_h
    assert_response :ok
    get "/v1/me/blocks", headers: @extra_h
    names = response.parsed_body["items"].map { _1["user"]["username"] }
    assert_equal 29, names.size
    assert_not_includes names, "blk30"
    assert_not_includes names, "blk29"
  end

  # --- Superadmin ---

  test "superadmin: los usuarios traen private" do
    old = ENV["SUPERADMIN_EMAILS"]
    ENV["SUPERADMIN_EMAILS"] = @admin.email
    get "/v1/superadmin/users", params: { q: "pri" }, headers: @admin_h
    assert_response :ok
    assert_equal true, response.parsed_body["items"].sole["private"]
  ensure
    ENV["SUPERADMIN_EMAILS"] = old
  end
end
