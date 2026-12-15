require "test_helper"

class MentionsTest < ActionDispatch::IntegrationTest
  setup do
    @rafa = create_user
    @ana = create_user(email: "ana@example.com", username: "ana")
    @luis = create_user(email: "luis@example.com", username: "luis")
    @cafe = create_cafe(name: "Café Imelda", place_id: "place_imelda")
    @checkin = Checkin.create!(user: @ana, cafe: @cafe, rating: 4.5, drink: "Latte")
    @rafa_h = sign_in(@rafa)
    @ana_h = sign_in(@ana)
    @luis_h = sign_in(@luis)
  end

  test "handle del lugar: del nombre sin ciudad, consecutivo si ya existe y fijo" do
    assert_equal "cafe-imelda", @cafe.handle
    other = create_cafe(name: "Cafe Imelda", place_id: "place_imelda_2")
    assert_equal "cafe-imelda-2", other.handle
    assert_equal "cafe-imelda-3", create_cafe(name: "CAFÉ  IMELDA!", place_id: "place_imelda_3").handle

    @cafe.update!(name: "Imelda Tostadores")
    assert_equal "cafe-imelda", @cafe.reload.handle
  end

  test "personas y lugares comparten el espacio de nombres" do
    # El lugar no toma el @ de una persona…
    assert_equal "luis-2", create_cafe(name: "Luis", place_id: "place_luis").handle
    # …ni la persona el de un lugar.
    create_cafe(name: "Praga", place_id: "place_praga")
    user = User.new(email: "p@example.com", username: "praga")
    assert_not user.valid?
    assert user.errors.of_kind?(:username, :not_available)
  end

  test "extraer handles del texto" do
    assert_equal %w[ana cafe-imelda], Handle.extract("Hola @Ana, vamos a @cafe-imelda. Escríbeme a rafa@example.com @ana")
    assert_equal %w[luis], Handle.extract("(@luis-)")
  end

  test "mencionar en un comentario: guarda, avisa y sale en el JSON" do
    @cafe.update!(owner: @luis)
    post "/v1/checkins/#{@checkin.id}/comments", params: { body: "@ana y @luis tienen que ir a @Cafe-Imelda y @nadie" }, headers: @rafa_h, as: :json
    assert_response :created
    mentions = response.parsed_body["mentions"]
    assert_equal [ %w[ana user], %w[cafe-imelda cafe], %w[luis user] ], mentions.map { [ _1["handle"], _1["type"] ] }.sort
    assert_equal @cafe.slug, mentions.find { _1["type"] == "cafe" }["slug"]
    assert_equal @cafe.id, mentions.find { _1["type"] == "cafe" }["id"]
    assert mentions.select { _1["type"] == "user" }.none? { _1.key?("id") }

    # Ana es la autora del check-in: le llega "comment", no además "mention". Luis: uno solo aunque lo mencionen
    # a él y a su lugar.
    assert_equal %w[comment], @ana.notifications.pluck(:kind)
    assert_equal %w[mention], @luis.notifications.pluck(:kind)

    get "/v1/notifications", headers: @luis_h
    item = response.parsed_body["items"].first
    assert_equal "mention", item["kind"]
    assert_equal @checkin.public_id, item["subject"]["public_id"]
    assert_equal Comment.last.id, item["subject"]["comment"]["id"]
    assert_nil item["subject"]["mentioned_place"]

    # El link sigue sirviendo si Luis cambia de username.
    @luis.update!(username: "luisito")
    get "/v1/checkins/#{@checkin.id}/comments"
    mention = response.parsed_body["items"].first["mentions"].find { _1["handle"] == "luis" }
    assert_equal "luisito", mention["username"]
  end

  test "el dueño del lugar se entera si mencionan su lugar" do
    @cafe.update!(owner: @luis)
    post "/v1/checkins/#{@checkin.id}/comments", params: { body: "El mejor: @cafe-imelda" }, headers: @rafa_h, as: :json
    assert_response :created
    notification = @luis.notifications.sole
    assert_equal "mention", notification.kind
    assert_equal "@rafa mencionó a Café Imelda: “El mejor: @cafe-imelda”", NotificationCopy.body(notification)
    get "/v1/notifications", headers: @luis_h
    assert_equal({ "slug" => @cafe.slug, "handle" => "cafe-imelda", "name" => "Café Imelda" }, response.parsed_body["items"].first["subject"]["mentioned_place"])
  end

  test "no avisa con bloqueo ni a quien no puede ver la calificación" do
    Block.create!(blocker: @luis, blocked: @rafa)
    post "/v1/checkins/#{@checkin.id}/comments", params: { body: "@luis mira" }, headers: @rafa_h, as: :json
    assert_response :created
    assert_empty response.parsed_body["mentions"]
    assert_empty @luis.notifications

    Block.delete_all
    @ana.update!(private: true)
    Follow.create!(follower: @rafa, followed: @ana)
    post "/v1/checkins/#{@checkin.id}/comments", params: { body: "@luis mira" }, headers: @rafa_h, as: :json
    assert_response :created
    assert_equal 1, response.parsed_body["mentions"].size
    assert_empty @luis.notifications
  end

  test "mencionar en la nota de la calificación" do
    post "/v1/checkins", params: { cafe_id: @cafe.id, rating: 5, note: "Con @luis en @cafe-imelda" }, headers: @rafa_h, as: :json
    assert_response :created
    checkin = Checkin.find_by!(public_id: response.parsed_body["checkin"]["public_id"])
    assert_equal 2, response.parsed_body["checkin"]["mentions"].size
    assert_equal 2, checkin.mentions.count
    notification = @luis.notifications.find_by!(kind: "mention")
    assert_equal checkin, notification.subject
    assert_equal "@rafa te mencionó: “Con @luis en @cafe-imelda”", NotificationCopy.body(notification)
  end

  test "mencionar en un mensaje: solo link, sin aviso extra; borrar el mensaje borra la mención" do
    post "/v1/conversations", params: { user_ids: [ @ana.id ] }, headers: @rafa_h, as: :json
    conversation_id = response.parsed_body["id"]
    post "/v1/conversations/#{conversation_id}/messages", params: { body: "¿Vamos a @cafe-imelda con @luis?" }, headers: @rafa_h, as: :json
    assert_response :created
    assert_equal %w[cafe-imelda luis], response.parsed_body["mentions"].map { _1["handle"] }.sort
    assert_empty @luis.notifications

    message = Message.find(response.parsed_body["id"])
    message.soft_delete!
    assert_empty message.mentions.reload
  end

  test "borrar comentario, check-in o cuenta limpia las menciones" do
    comment = @checkin.comments.create!(user: @rafa, body: "@luis")
    assert_equal 1, Mention.count
    @checkin.destroy!
    assert_equal 0, Mention.count

    Comment.create!(checkin: Checkin.create!(user: @rafa, cafe: @cafe, rating: 4), user: @rafa, body: "@luis")
    assert_equal 1, Mention.count
    @luis.destroy!
    assert_equal 0, Mention.count
    assert comment
  end

  test "autocompletado: personas (las que sigues primero) y lugares" do
    get "/v1/mentions/suggestions", params: { q: "a" }
    assert_response :unauthorized

    Follow.create!(follower: @rafa, followed: @luis)
    create_user(email: "ab@example.com", username: "abril")
    get "/v1/mentions/suggestions", params: { q: "@" }, headers: @rafa_h
    assert_equal [], response.parsed_body["items"]

    get "/v1/mentions/suggestions", params: { q: "caf" }, headers: @rafa_h
    assert_equal [ { "type" => "cafe", "handle" => "cafe-imelda", "slug" => @cafe.slug, "name" => "Café Imelda", "kind" => "coffee", "city_name" => "Tijuana" } ],
      response.parsed_body["items"]

    @luis.update!(display_name: "Luis Abarca")
    get "/v1/mentions/suggestions", params: { q: "ab" }, headers: @rafa_h
    assert_equal %w[luis abril], response.parsed_body["items"].map { _1["handle"] }

    Block.create!(blocker: @ana, blocked: @rafa)
    get "/v1/mentions/suggestions", params: { q: "ana" }, headers: @rafa_h
    assert_empty response.parsed_body["items"]
  end
end
