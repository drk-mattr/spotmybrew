require "test_helper"

class ChatTest < ActionDispatch::IntegrationTest
  include ActiveJob::TestHelper
  include ActionCable::TestHelper

  setup do
    @rafa = create_user
    @ana = create_user(email: "ana@example.com", username: "ana")
    @beto = create_user(email: "beto@example.com", username: "beto")
    @caro = create_user(email: "caro@example.com", username: "caro")
    @rafa_h = sign_in(@rafa)
    @ana_h = sign_in(@ana)
    @beto_h = sign_in(@beto)
  end

  def blob(content_type: "image/jpeg", filename: "foto.jpg", size: nil)
    io = StringIO.new(size ? "x" * size : "fake")
    ActiveStorage::Blob.create_and_upload!(io: io, filename: filename, content_type: content_type)
  end

  def direct(from_headers, to_user)
    post "/v1/conversations", params: { user_ids: [ to_user.id ] }, headers: from_headers, as: :json
    response.parsed_body["id"]
  end

  def say(headers, conversation_id, body = "hola", **extra)
    post "/v1/conversations/#{conversation_id}/messages", params: { body: body, **extra }, headers: headers, as: :json
    response.parsed_body
  end

  def list(headers, folder = "inbox")
    get "/v1/conversations", params: { folder: folder }, headers: headers
    assert_response :ok
    response.parsed_body
  end

  def broadcasts_for(user)
    broadcasts(UserChannel.broadcasting_for(user)).map { JSON.parse(_1) }
  end

  # Permisos

  test "todo el chat pide sesión" do
    get "/v1/conversations"
    assert_response :unauthorized
    get "/v1/conversations/unread_count"
    assert_response :unauthorized
    post "/v1/conversations", params: { user_ids: [ @ana.id ] }, as: :json
    assert_response :unauthorized
  end

  test "solo los miembros ven y escriben en una conversación" do
    id = direct(@rafa_h, @ana)
    say(@rafa_h, id)
    get "/v1/conversations/#{id}", headers: @beto_h
    assert_response :not_found
    get "/v1/conversations/#{id}/messages", headers: @beto_h
    assert_response :not_found
    post "/v1/conversations/#{id}/messages", params: { body: "x" }, headers: @beto_h, as: :json
    assert_response :not_found
    post "/v1/conversations/#{id}/read", headers: @beto_h, as: :json
    assert_response :not_found
  end

  # Directs y Desconocidos

  test "direct: find-or-create, uno por par, y la forma de la conversación" do
    post "/v1/conversations", params: { user_ids: [ @ana.id ] }, headers: @rafa_h, as: :json
    assert_response :created
    body = response.parsed_body
    assert_equal "direct", body["kind"]
    assert_equal "ana", body["title"]
    assert_equal "ana", body["other_user"]["username"]
    assert_equal 2, body["members_count"]
    assert_equal %w[rafa ana].sort, body["members"].map { _1["username"] }.sort
    assert_equal "inbox", body["folder"]
    assert_equal false, body["muted"]
    assert_nil body["last_message"]

    post "/v1/conversations", params: { user_ids: [ @ana.id ] }, headers: @rafa_h, as: :json
    assert_response :ok
    assert_equal body["id"], response.parsed_body["id"]
    post "/v1/conversations", params: { user_ids: [ @rafa.id ] }, headers: @ana_h, as: :json
    assert_equal body["id"], response.parsed_body["id"]
    assert_equal 1, Conversation.count

    # Sin mensajes no sale en la bandeja de nadie.
    assert_empty list(@rafa_h)["items"]
    assert_empty list(@ana_h, "strangers")["items"]
  end

  test "validaciones al crear" do
    post "/v1/conversations", params: { user_ids: [] }, headers: @rafa_h, as: :json
    assert_response :unprocessable_entity
    assert_equal "Elige al menos a una persona", response.parsed_body["error"]
    post "/v1/conversations", params: { user_ids: [ @rafa.id ] }, headers: @rafa_h, as: :json
    assert_response :unprocessable_entity
    post "/v1/conversations", params: { user_ids: [ 0 ] }, headers: @rafa_h, as: :json
    assert_response :unprocessable_entity

    @ana.ban!
    post "/v1/conversations", params: { user_ids: [ @ana.id ] }, headers: @rafa_h, as: :json
    assert_response :unprocessable_entity
    assert_equal "No puedes escribirle a esta persona", response.parsed_body["error"]
    post "/v1/conversations", params: { user_ids: [ @ana.id, @beto.id ] }, headers: @rafa_h, as: :json
    assert_response :unprocessable_entity
  end

  test "Desconocidos: cae ahí si no sigues a quien escribe; contestar lo mueve a la bandeja" do
    id = direct(@rafa_h, @ana)
    message = say(@rafa_h, id, "hola ana")
    assert_equal "text", message["kind"]
    assert_equal "rafa", message["user"]["username"]

    assert_equal [ id ], list(@rafa_h)["items"].map { _1["id"] }
    assert_empty list(@ana_h)["items"]
    strangers = list(@ana_h, "strangers")["items"]
    assert_equal [ id ], strangers.map { _1["id"] }
    assert_equal "strangers", strangers.first["folder"]
    assert_equal 1, strangers.first["unread_count"]
    assert_equal "hola ana", strangers.first["last_message"]["body"]

    get "/v1/conversations/unread_count", headers: @ana_h
    assert_equal({ "inbox" => 0, "strangers" => 1 }, response.parsed_body)

    say(@ana_h, id, "hola")
    assert_equal [ id ], list(@ana_h)["items"].map { _1["id"] }
    assert_empty list(@ana_h, "strangers")["items"]
    assert_equal 0, list(@ana_h)["items"].first["unread_count"]
  end

  test "si sigues a quien te escribe, va directo a la bandeja; PATCH folder=inbox acepta" do
    Follow.create!(follower: @ana, followed: @rafa)
    id = direct(@rafa_h, @ana)
    say(@rafa_h, id)
    assert_equal [ id ], list(@ana_h)["items"].map { _1["id"] }

    id2 = direct(@beto_h, @ana)
    say(@beto_h, id2)
    assert_equal [ id2 ], list(@ana_h, "strangers")["items"].map { _1["id"] }
    patch "/v1/conversations/#{id2}", params: { folder: "inbox" }, headers: @ana_h, as: :json
    assert_response :ok
    assert_equal "inbox", response.parsed_body["folder"]
    patch "/v1/conversations/#{id2}", params: { folder: "strangers" }, headers: @ana_h, as: :json
    assert_response :unprocessable_entity
  end

  test "bloqueo: no se puede crear ni escribir en un direct, en ninguna dirección" do
    id = direct(@rafa_h, @ana)
    say(@rafa_h, id)
    Block.create!(blocker: @ana, blocked: @rafa)

    post "/v1/conversations/#{id}/messages", params: { body: "x" }, headers: @rafa_h, as: :json
    assert_response :unprocessable_entity
    assert_equal "No puedes escribirle a esta persona", response.parsed_body["error"]
    post "/v1/conversations/#{id}/messages", params: { body: "x" }, headers: @ana_h, as: :json
    assert_response :unprocessable_entity
    post "/v1/conversations", params: { user_ids: [ @rafa.id ] }, headers: @ana_h, as: :json
    assert_response :unprocessable_entity
  end

  test "salir de un direct lo quita de tu lista hasta que llegue algo nuevo (sin el historial)" do
    id = direct(@rafa_h, @ana)
    say(@rafa_h, id, "viejo")
    delete "/v1/conversations/#{id}/members/ana", headers: @ana_h
    assert_response :no_content
    assert_empty list(@ana_h, "strangers")["items"]
    get "/v1/conversations/#{id}", headers: @ana_h
    assert_response :not_found

    say(@rafa_h, id, "nuevo")
    item = list(@ana_h, "strangers")["items"].sole
    assert_equal "nuevo", item["last_message"]["body"]
    get "/v1/conversations/#{id}/messages", headers: @ana_h
    assert_equal [ "nuevo" ], response.parsed_body["items"].map { _1["body"] }
  end

  # Mensajes

  test "mensajes: tipos, paginado (nuevos primero) y límites" do
    id = direct(@rafa_h, @ana)
    post "/v1/conversations/#{id}/messages", params: { body: "  " }, headers: @rafa_h, as: :json
    assert_response :unprocessable_entity
    assert_equal "Escribe un mensaje o adjunta algo", response.parsed_body["error"]
    post "/v1/conversations/#{id}/messages", params: { body: "x" * 2001 }, headers: @rafa_h, as: :json
    assert_response :unprocessable_entity

    photo = say(@rafa_h, id, "", photo: blob.signed_id)
    assert_equal "photo", photo["kind"]
    assert photo["photo_url"].present?

    video = say(@rafa_h, id, "mira", video: blob(content_type: "video/mp4", filename: "v.mp4").signed_id,
      poster: blob.signed_id, duration_ms: 12_000)
    assert_equal "video", video["kind"]
    assert video["video_url"].present?
    assert video["poster_url"].present?
    assert_equal 12_000, video["duration_ms"]

    post "/v1/conversations/#{id}/messages", params: { video: blob.signed_id }, headers: @rafa_h, as: :json
    assert_response :unprocessable_entity
    post "/v1/conversations/#{id}/messages", params: { photo: blob(content_type: "video/mp4").signed_id }, headers: @rafa_h, as: :json
    assert_response :unprocessable_entity
    post "/v1/conversations/#{id}/messages", params: { video: blob(content_type: "video/mp4").signed_id, duration_ms: 61_000 },
      headers: @rafa_h, as: :json
    assert_response :unprocessable_entity

    42.times { |i| Message.create!(conversation_id: id, user: @ana, kind: "text", body: "m#{i}") }
    get "/v1/conversations/#{id}/messages", headers: @ana_h
    page = response.parsed_body
    assert_equal 40, page["items"].size
    assert_equal "m41", page["items"].first["body"]
    get "/v1/conversations/#{id}/messages", params: { before: page["next_before"] }, headers: @ana_h
    assert_equal [ "m1", "m0", "mira", nil ], response.parsed_body["items"].map { _1["body"] }
    assert_nil response.parsed_body["next_before"]
  end

  test "borrar: solo el tuyo, queda Mensaje eliminado sin contenido" do
    id = direct(@rafa_h, @ana)
    message = say(@rafa_h, id, "ups", photo: blob.signed_id)
    delete "/v1/messages/#{message['id']}", headers: @ana_h
    assert_response :forbidden

    assert_enqueued_jobs 1, only: ActiveStorage::PurgeJob do
      delete "/v1/messages/#{message['id']}", headers: @rafa_h
    end
    assert_response :no_content
    get "/v1/conversations/#{id}/messages", headers: @rafa_h
    item = response.parsed_body["items"].sole
    assert item["deleted"]
    assert_nil item["body"]
    assert_nil item["photo_url"]
  end

  test "leído y no leídos; GET /v1/me trae unread_messages (bandeja)" do
    Follow.create!(follower: @ana, followed: @rafa)
    id = direct(@rafa_h, @ana)
    m1 = say(@rafa_h, id, "uno")
    m2 = say(@rafa_h, id, "dos")
    assert_equal 2, list(@ana_h)["items"].first["unread_count"]
    get "/v1/me", headers: @ana_h
    assert_equal 1, response.parsed_body["unread_messages"]
    get "/v1/me", headers: @rafa_h
    assert_equal 0, response.parsed_body["unread_messages"]

    post "/v1/conversations/#{id}/read", params: { message_id: m1["id"] }, headers: @ana_h, as: :json
    assert_response :ok
    assert_equal m1["id"], response.parsed_body["message_id"]
    assert_equal({ "inbox" => 1, "strangers" => 0 }, response.parsed_body["unread"])
    assert_equal 1, list(@ana_h)["items"].first["unread_count"]

    post "/v1/conversations/#{id}/read", headers: @ana_h, as: :json
    assert_equal m2["id"], response.parsed_body["message_id"]
    # No se regresa a uno anterior.
    post "/v1/conversations/#{id}/read", params: { message_id: m1["id"] }, headers: @ana_h, as: :json
    assert_equal m2["id"], response.parsed_body["message_id"]
    get "/v1/me", headers: @ana_h
    assert_equal 0, response.parsed_body["unread_messages"]

    # "Visto": el otro ve hasta dónde leíste.
    get "/v1/conversations/#{id}", headers: @rafa_h
    assert_equal m2["id"], response.parsed_body["seen_message_id"]
  end

  test "lista paginada con cursor por last_message_at" do
    users = 22.times.map { |i| create_user(email: "u#{i}@example.com", username: "user#{i}") }
    users.each { |user| say(@rafa_h, direct(@rafa_h, user), "hola #{user.username}") }
    first = list(@rafa_h)
    assert_equal 20, first["items"].size
    assert_equal "user21", first["items"].first["title"]
    get "/v1/conversations", params: { cursor: first["next_cursor"] }, headers: @rafa_h
    assert_equal %w[user1 user0], response.parsed_body["items"].map { _1["title"] }
    assert_nil response.parsed_body["next_cursor"]
  end

  # Grupos

  test "grupos: crear, admin, renombrar, agregar, quitar, salirse y mensajes de sistema" do
    post "/v1/conversations", params: { user_ids: [ @ana.id, @beto.id ], title: "Cafeteros" }, headers: @rafa_h, as: :json
    assert_response :created
    group = response.parsed_body
    id = group["id"]
    assert_equal "group", group["kind"]
    assert_equal "Cafeteros", group["title"]
    assert_equal "admin", group["role"]
    assert_equal 3, group["members_count"]

    get "/v1/conversations/#{id}/messages", headers: @rafa_h
    assert_equal "@rafa creó el grupo", response.parsed_body["items"].first["body"]
    assert_equal "created", response.parsed_body["items"].first["system"]["event"]

    patch "/v1/conversations/#{id}", params: { title: "Nuevo" }, headers: @ana_h, as: :json
    assert_response :unprocessable_entity
    assert_equal "Solo los admins del grupo pueden hacer eso", response.parsed_body["error"]
    patch "/v1/conversations/#{id}", params: { title: "Nuevo" }, headers: @rafa_h, as: :json
    assert_response :ok
    assert_equal "Nuevo", response.parsed_body["title"]

    post "/v1/conversations/#{id}/members", params: { user_ids: [ @caro.id ] }, headers: @ana_h, as: :json
    assert_response :unprocessable_entity
    post "/v1/conversations/#{id}/members", params: { user_ids: [ @caro.id ] }, headers: @rafa_h, as: :json
    assert_response :ok
    assert_equal 4, response.parsed_body["members_count"]

    delete "/v1/conversations/#{id}/members/caro", headers: @ana_h
    assert_response :unprocessable_entity
    delete "/v1/conversations/#{id}/members/caro", headers: @rafa_h
    assert_response :no_content
    delete "/v1/conversations/#{id}/members/beto", headers: @beto_h
    assert_response :no_content

    get "/v1/conversations/#{id}/messages", headers: @ana_h
    assert_equal [ "@beto salió del grupo", "@rafa sacó a @caro", "@rafa agregó a @caro", "@rafa le cambió el nombre al grupo: “Nuevo”", "@rafa creó el grupo" ],
      response.parsed_body["items"].map { _1["body"] }

    # El admin se sale: el miembro más antiguo pasa a ser admin.
    delete "/v1/conversations/#{id}/members/rafa", headers: @rafa_h
    assert_response :no_content
    assert ConversationMember.find_by(conversation_id: id, user: @ana).admin?
    get "/v1/conversations/#{id}", headers: @rafa_h
    assert_response :not_found
  end

  test "grupos: en inglés los mensajes de sistema salen traducidos" do
    @ana.update!(locale: "en")
    post "/v1/conversations", params: { user_ids: [ @ana.id, @beto.id ] }, headers: @rafa_h, as: :json
    id = response.parsed_body["id"]
    get "/v1/conversations/#{id}/messages", headers: sign_in(@ana)
    assert_equal "@rafa created the group", response.parsed_body["items"].first["body"]
    get "/v1/conversations", params: { folder: "strangers" }, headers: sign_in(@ana)
    assert_nil response.parsed_body["items"].first["title"]
  end

  test "grupos: límite de 50, bloqueos y Desconocidos por quien te agrega" do
    users = 50.times.map { |i| User.create!(email: "g#{i}@example.com", username: "grp#{i}") }
    post "/v1/conversations", params: { user_ids: users.map(&:id) }, headers: @rafa_h, as: :json
    assert_response :unprocessable_entity
    assert_equal "Un grupo puede tener hasta 50 personas", response.parsed_body["error"]

    post "/v1/conversations", params: { user_ids: users.first(48).map(&:id) + [ @ana.id ] }, headers: @rafa_h, as: :json
    assert_response :created
    id = response.parsed_body["id"]
    post "/v1/conversations/#{id}/members", params: { user_ids: [ @beto.id, @caro.id ] }, headers: @rafa_h, as: :json
    assert_response :unprocessable_entity

    Block.create!(blocker: @beto, blocked: @rafa)
    post "/v1/conversations", params: { user_ids: [ @ana.id, @beto.id ] }, headers: @rafa_h, as: :json
    assert_response :unprocessable_entity
    assert_equal "No puedes agregar a @beto", response.parsed_body["error"]

    Follow.create!(follower: @ana, followed: @rafa)
    post "/v1/conversations", params: { user_ids: [ @ana.id, @caro.id ] }, headers: @rafa_h, as: :json
    group = Conversation.find(response.parsed_body["id"])
    assert_equal "inbox", group.members.find_by(user: @ana).folder
    assert_equal "strangers", group.members.find_by(user: @caro).folder
  end

  test "grupos: los mensajes de alguien que bloqueaste se te ocultan" do
    post "/v1/conversations", params: { user_ids: [ @ana.id, @beto.id ] }, headers: @rafa_h, as: :json
    id = response.parsed_body["id"]
    say(@beto_h, id, "de beto")
    say(@ana_h, id, "de ana")
    Block.create!(blocker: @rafa, blocked: @beto)

    get "/v1/conversations/#{id}/messages", headers: @rafa_h
    assert_not_includes response.parsed_body["items"].map { _1["body"] }, "de beto"
    post "/v1/conversations/#{id}/read", headers: @rafa_h, as: :json
    say(@beto_h, id, "otra de beto")
    assert_equal 0, list(@rafa_h)["items"].first["unread_count"]
    assert_equal "de ana", list(@rafa_h)["items"].first["last_message"]["body"]
    # Beto sigue pudiendo escribir en el grupo y los demás lo ven.
    get "/v1/conversations/#{id}/messages", headers: @ana_h
    assert_includes response.parsed_body["items"].map { _1["body"] }, "otra de beto"
  end

  test "silenciar" do
    id = direct(@rafa_h, @ana)
    patch "/v1/conversations/#{id}", params: { muted: true }, headers: @rafa_h, as: :json
    assert_response :ok
    assert_equal true, response.parsed_body["muted"]
    patch "/v1/conversations/#{id}", params: { muted: false }, headers: @rafa_h, as: :json
    assert_equal false, response.parsed_body["muted"]
  end

  # Compartir

  test "compartir una calificación por chat (direct nuevo y conversación existente)" do
    cafe = create_cafe(name: "Café X")
    checkin = Checkin.create!(user: @caro, cafe: cafe, rating: 4.5, drink: "Latte")
    post "/v1/conversations", params: { user_ids: [ @ana.id, @beto.id ] }, headers: @rafa_h, as: :json
    group_id = response.parsed_body["id"]

    post "/v1/checkins/#{checkin.id}/share", params: { user_ids: [ @ana.id ], conversation_ids: [ group_id ], body: "pruébalo" },
      headers: @rafa_h, as: :json
    assert_response :created
    ids = response.parsed_body["conversation_ids"]
    assert_equal 2, ids.size
    assert_includes ids, group_id

    get "/v1/conversations/#{group_id}/messages", headers: @ana_h
    shared = response.parsed_body["items"].first
    assert_equal "checkin", shared["kind"]
    assert_equal "pruébalo", shared["body"]
    assert_equal checkin.id, shared["checkin"]["id"]
    assert_equal "Café X", shared["checkin"]["cafe"]["name"]

    # Si quien lo ve tiene bloqueo con el autor, la tarjeta sale null.
    Block.create!(blocker: @ana, blocked: @caro)
    get "/v1/conversations/#{group_id}/messages", headers: @ana_h
    assert_nil response.parsed_body["items"].first["checkin"]
  end

  test "compartir: validaciones, todo o nada" do
    checkin = Checkin.create!(user: @caro, cafe: create_cafe, rating: 4)
    post "/v1/checkins/#{checkin.id}/share", params: {}, headers: @rafa_h, as: :json
    assert_response :unprocessable_entity
    Block.create!(blocker: @beto, blocked: @rafa)
    post "/v1/checkins/#{checkin.id}/share", params: { user_ids: [ @ana.id, @beto.id ] }, headers: @rafa_h, as: :json
    assert_response :unprocessable_entity
    assert_equal 0, Message.count
    post "/v1/checkins/#{checkin.id}/share", params: { conversation_ids: [ 999 ] }, headers: @rafa_h, as: :json
    assert_response :not_found

    Block.create!(blocker: @caro, blocked: @rafa)
    post "/v1/checkins/#{checkin.id}/share", params: { user_ids: [ @ana.id ] }, headers: @rafa_h, as: :json
    assert_response :not_found
  end

  # Push

  test "push de mensajes: setting, silencio, viendo, bloqueo y Desconocidos una sola vez" do
    Device.create!(user: @ana, token: "ana-ios", platform: "ios")
    Device.create!(user: @rafa, token: "rafa-ios", platform: "ios")
    id = direct(@rafa_h, @ana)

    assert_enqueued_jobs 1, only: MessagePushJob do
      say(@rafa_h, id, "uno")
    end
    perform_enqueued_jobs(only: MessagePushJob)
    delivery = PushDelivery.where(user: @ana).sole
    assert_equal [ "message", "skipped" ], [ delivery.kind, delivery.status ]

    # Desconocidos: solo el primero hasta que conteste.
    say(@rafa_h, id, "dos")
    perform_enqueued_jobs(only: MessagePushJob)
    assert_equal 1, PushDelivery.where(user: @ana).count

    say(@ana_h, id, "hola")
    perform_enqueued_jobs(only: MessagePushJob)
    assert_equal 1, PushDelivery.where(user: @rafa).count
    say(@rafa_h, id, "tres")
    perform_enqueued_jobs(only: MessagePushJob)
    assert_equal 2, PushDelivery.where(user: @ana).count

    member = ConversationMember.find_by(conversation_id: id, user: @ana)
    member.mute!(true)
    say(@rafa_h, id, "silenciado")
    perform_enqueued_jobs(only: MessagePushJob)
    assert_equal 2, PushDelivery.where(user: @ana).count
    member.mute!(false)

    member.update!(viewing_at: Time.current)
    say(@rafa_h, id, "viendo")
    perform_enqueued_jobs(only: MessagePushJob)
    assert_equal 2, PushDelivery.where(user: @ana).count
    member.update!(viewing_at: 5.minutes.ago)

    @ana.update!(push_settings: { "message" => false })
    say(@rafa_h, id, "apagado")
    perform_enqueued_jobs(only: MessagePushJob)
    assert_equal 2, PushDelivery.where(user: @ana).count
  end

  test "push de mensajes: texto y destino" do
    Device.create!(user: @ana, token: "ana-ios", platform: "ios")
    Follow.create!(follower: @ana, followed: @rafa)
    @rafa.update!(display_name: "Rafa D")
    id = direct(@rafa_h, @ana)
    message = Message.create!(conversation_id: id, user: @rafa, kind: "text", body: "¿vamos por un café?")
    push = MessageCopy.push(message, @ana)
    assert_equal "Rafa D", push.title
    assert_equal "@rafa: ¿vamos por un café?", push.body
    assert_equal({ type: "conversation", id: id }, push.data[:target])
    assert_equal 1, push.badge

    photo = Message.create!(conversation_id: id, user: @rafa, kind: "photo", photo: blob.signed_id)
    assert_equal "@rafa: 📷 Foto", MessageCopy.push(photo, @ana).body
    assert_equal "@rafa te mandó un mensaje", MessageCopy.push(message, @ana, stranger: true).body
    I18n.with_locale(:en) { assert_equal "@rafa: 📷 Photo", MessageCopy.push(photo, @ana).body }
  end

  # Tiempo real

  test "broadcasts: mensaje a cada miembro con su conversación, leído y conversación" do
    id = direct(@rafa_h, @ana)
    say(@rafa_h, id, "hola")
    to_ana = broadcasts_for(@ana).last
    assert_equal "message", to_ana["type"]
    assert_equal "hola", to_ana["message"]["body"]
    assert_equal "strangers", to_ana["conversation"]["folder"]
    assert_equal 1, to_ana["conversation"]["unread_count"]
    assert_equal "message", broadcasts_for(@rafa).last["type"]

    post "/v1/conversations/#{id}/read", headers: @ana_h, as: :json
    read = broadcasts_for(@rafa).last
    assert_equal({ "type" => "read", "conversation_id" => id, "user_id" => @ana.id, "message_id" => Message.last.id }, read)

    patch "/v1/conversations/#{id}", params: { muted: true }, headers: @ana_h, as: :json
    assert_equal "conversation", broadcasts_for(@ana).last["type"]
    assert_equal true, broadcasts_for(@ana).last["conversation"]["muted"]

    # Bloqueado en un grupo: a quien bloqueó no le llega.
    post "/v1/conversations", params: { user_ids: [ @ana.id, @beto.id ] }, headers: @rafa_h, as: :json
    group_id = response.parsed_body["id"]
    Block.create!(blocker: @ana, blocked: @beto)
    assert_no_broadcasts(UserChannel.broadcasting_for(@ana)) { say(@beto_h, group_id, "x") }

    delete "/v1/conversations/#{group_id}/members/beto", headers: @rafa_h
    assert_equal({ "type" => "conversation_removed", "conversation_id" => group_id }, broadcasts_for(@beto).last)
  end

  # Reportes y cuentas

  test "reportar un mensaje (solo miembros) y moderarlo" do
    admin = create_user(email: "admin@example.com", username: "admin")
    admin.update!(admin: true)
    id = direct(@rafa_h, @ana)
    message = say(@rafa_h, id, "algo feo")

    post "/v1/reports", params: { target_type: "message", target_id: message["id"], reason: "ofensivo" }, headers: @beto_h, as: :json
    assert_response :not_found
    post "/v1/reports", params: { target_type: "message", target_id: message["id"], reason: "ofensivo" }, headers: @rafa_h, as: :json
    assert_response :unprocessable_entity
    post "/v1/reports", params: { target_type: "message", target_id: message["id"], reason: "ofensivo" }, headers: @ana_h, as: :json
    assert_response :created

    get "/v1/admin/reports", headers: sign_in(admin)
    item = response.parsed_body["items"].sole
    assert_equal "message", item["target_type"]
    assert_equal "algo feo", item["target"]["body"]

    post "/v1/admin/reports/#{item['id']}/review", params: { action: "remove" }, headers: sign_in(admin), as: :json
    assert_response :ok
    assert Message.find(message["id"]).deleted?
    assert_equal "delete_message", AdminAction.last.action
    assert_not AdminAction.last.details.key?("body")
  end

  test "borrar cuenta: sus mensajes quedan como Usuario eliminado · Mensaje eliminado" do
    post "/v1/conversations", params: { user_ids: [ @ana.id, @beto.id ] }, headers: @rafa_h, as: :json
    id = response.parsed_body["id"]
    say(@rafa_h, id, "me voy", photo: blob.signed_id)
    say(@ana_h, id, "ok")

    delete "/v1/me", params: { confirm: "ELIMINAR" }, headers: @rafa_h, as: :json
    assert_response :no_content

    get "/v1/conversations/#{id}/messages", headers: @ana_h
    items = response.parsed_body["items"]
    gone = items.find { _1["kind"] == "photo" }
    assert_nil gone["user"]
    assert gone["deleted"]
    assert_nil gone["body"]
    assert_equal "Usuario eliminado creó el grupo", items.last["body"]
    assert_equal 2, Conversation.find(id).active_members.count
    assert ConversationMember.find_by(conversation_id: id, user: @ana).admin?
  end
end
