require "test_helper"

class CommentsTest < ActionDispatch::IntegrationTest
  setup do
    @rafa = create_user
    @ana = User.create!(email: "ana@example.com", username: "ana", comments_enabled: true)
    @luis = create_user(email: "luis@example.com", username: "luis")
    @cafe = create_cafe(name: "Café X")
    @checkin = Checkin.create!(user: @ana, cafe: @cafe, rating: 4.5, drink: "Latte")
    @headers = sign_in(@rafa)
    @ana_headers = sign_in(@ana)
  end

  test "comentar pide sesión; leer es público" do
    post "/v1/checkins/#{@checkin.id}/comments", params: { body: "Hola" }, as: :json
    assert_response :unauthorized
    get "/v1/checkins/#{@checkin.id}/comments"
    assert_response :ok
    assert_equal({ "items" => [], "next_before" => nil }, response.parsed_body)
  end

  test "comentar: 201, contador, aviso al autor y forma del JSON" do
    post "/v1/checkins/#{@checkin.id}/comments", params: { body: "  ¡Qué buen latte!  " }, headers: @headers, as: :json
    assert_response :created
    body = response.parsed_body
    assert_equal %w[body can_delete can_edit created_at edited_at id mentions user], body.keys.sort
    assert_equal "¡Qué buen latte!", body["body"]
    assert_equal "rafa", body["user"]["username"]
    assert_equal true, body["can_delete"]
    assert_equal 1, @checkin.reload.comments_count

    notification = @ana.notifications.sole
    assert_equal "comment", notification.kind
    assert_equal Comment.last, notification.subject

    get "/v1/notifications", headers: @ana_headers
    subject = response.parsed_body["items"].first["subject"]
    assert_equal "checkin", subject["type"]
    assert_equal @checkin.id, subject["id"]
    assert_equal({ "id" => Comment.last.id, "body" => "¡Qué buen latte!" }, subject["comment"])

    # Un aviso por comentario (no se deduplican).
    post "/v1/checkins/#{@checkin.id}/comments", params: { body: "Otra vez" }, headers: @headers, as: :json
    assert_equal 2, @ana.notifications.where(kind: "comment").count
    # Comentar lo tuyo no avisa.
    post "/v1/checkins/#{@checkin.id}/comments", params: { body: "Gracias" }, headers: @ana_headers, as: :json
    assert_response :created
    assert_equal 2, @ana.notifications.where(kind: "comment").count
    assert_equal 3, @checkin.reload.comments_count
  end

  test "422 si el autor no habilitó comentarios, pero se leen los existentes" do
    Comment.create!(checkin: @checkin, user: @rafa, body: "Antes")
    @ana.update!(comments_enabled: false)

    post "/v1/checkins/#{@checkin.id}/comments", params: { body: "Hola" }, headers: @headers, as: :json
    assert_response :unprocessable_entity
    assert_equal "Los comentarios están desactivados", response.parsed_body["error"]

    @rafa.update!(locale: "en")
    post "/v1/checkins/#{@checkin.id}/comments", params: { body: "Hola" }, headers: @headers, as: :json
    assert_equal "Comments are turned off", response.parsed_body["error"]

    get "/v1/checkins/#{@checkin.id}/comments"
    assert_equal [ "Antes" ], response.parsed_body["items"].map { _1["body"] }
  end

  test "422 por cuerpo vacío o de más de 500" do
    post "/v1/checkins/#{@checkin.id}/comments", params: { body: "   " }, headers: @headers, as: :json
    assert_response :unprocessable_entity
    post "/v1/checkins/#{@checkin.id}/comments", params: { body: "a" * 501 }, headers: @headers, as: :json
    assert_response :unprocessable_entity
    assert_equal 0, Comment.count
  end

  test "422 con bloqueo en cualquier dirección; los bloqueados no se ven en la lista" do
    Comment.create!(checkin: @checkin, user: @luis, body: "De Luis")
    Block.create!(blocker: @ana, blocked: @rafa)
    post "/v1/checkins/#{@checkin.id}/comments", params: { body: "Hola" }, headers: @headers, as: :json
    assert_response :unprocessable_entity

    Block.delete_all
    Block.create!(blocker: @rafa, blocked: @ana)
    post "/v1/checkins/#{@checkin.id}/comments", params: { body: "Hola" }, headers: @headers, as: :json
    assert_response :unprocessable_entity

    Block.create!(blocker: @rafa, blocked: @luis)
    get "/v1/checkins/#{@checkin.id}/comments", headers: @headers
    assert_empty response.parsed_body["items"]
    get "/v1/checkins/#{@checkin.id}/comments"
    assert_equal 1, response.parsed_body["items"].size
  end

  test "los comentarios de baneados no se ven y su check-in es 404" do
    Comment.create!(checkin: @checkin, user: @luis, body: "De Luis")
    @luis.ban!
    get "/v1/checkins/#{@checkin.id}/comments"
    assert_empty response.parsed_body["items"]

    @ana.ban!
    get "/v1/checkins/#{@checkin.id}/comments"
    assert_response :not_found
    post "/v1/checkins/#{@checkin.id}/comments", params: { body: "Hola" }, headers: @headers, as: :json
    assert_response :not_found
  end

  test "paginado de 30: más viejos primero dentro de la página, next_before trae los anteriores" do
    35.times { |i| Comment.create!(checkin: @checkin, user: @rafa, body: "c#{i}") }

    get "/v1/checkins/#{@checkin.id}/comments", headers: @headers
    body = response.parsed_body
    assert_equal 30, body["items"].size
    assert_equal (5..34).map { "c#{_1}" }, body["items"].map { _1["body"] }
    assert_equal body["items"].first["id"], body["next_before"]

    get "/v1/checkins/#{@checkin.id}/comments", params: { before: body["next_before"] }
    body = response.parsed_body
    assert_equal (0..4).map { "c#{_1}" }, body["items"].map { _1["body"] }
    assert_nil body["next_before"]
    assert_not body["items"].first.key?("can_delete")
  end

  test "borrar: autor del comentario, autor del post o admin; los demás 403" do
    comment = Comment.create!(checkin: @checkin, user: @rafa, body: "Hola")
    luis = sign_in(@luis)

    get "/v1/checkins/#{@checkin.id}/comments", headers: luis
    assert_equal false, response.parsed_body["items"].first["can_delete"]
    delete "/v1/comments/#{comment.id}", headers: luis
    assert_response :forbidden

    delete "/v1/comments/#{comment.id}", headers: @ana_headers
    assert_response :no_content
    assert_equal 0, @checkin.reload.comments_count
    assert_equal 0, Notification.where(kind: "comment").count

    comment = Comment.create!(checkin: @checkin, user: @rafa, body: "Hola")
    delete "/v1/comments/#{comment.id}", headers: @headers
    assert_response :no_content

    comment = Comment.create!(checkin: @checkin, user: @rafa, body: "Hola")
    admin = User.create!(email: "boss@example.com", username: "boss", admin: true)
    delete "/v1/comments/#{comment.id}", headers: sign_in(admin)
    assert_response :no_content
    assert_equal "delete_comment", AdminAction.last.action
    assert_equal 0, @checkin.reload.comments_count
  end

  test "el check-in trae comments_count y comments_enabled del autor" do
    Comment.create!(checkin: @checkin, user: @rafa, body: "Hola")
    get "/v1/users/ana/checkins", params: { before: @checkin.id + 1 }
    item = response.parsed_body["items"].first
    assert_equal 1, item["comments_count"]
    assert_equal true, item["comments_enabled"]
  end

  test "borrar el check-in o la cuenta borra comentarios, avisos y recalcula" do
    other = Checkin.create!(user: @luis, cafe: @cafe, rating: 3)
    @luis.update!(comments_enabled: true)
    Comment.create!(checkin: @checkin, user: @rafa, body: "En el de Ana")
    Comment.create!(checkin: other, user: @rafa, body: "En el de Luis")
    assert_equal 2, Notification.where(kind: "comment").count

    @checkin.destroy!
    assert_equal 1, Comment.count
    assert_equal 1, Notification.where(kind: "comment").count

    @rafa.destroy_account!
    assert_equal 0, Comment.count
    assert_equal 0, other.reload.comments_count
    assert_equal 0, Notification.where(kind: "comment").count
  end

  test "reportar un comentario y que el admin lo borre o banee al autor" do
    comment = Comment.create!(checkin: @checkin, user: @luis, body: "Spam spam")
    post "/v1/reports", params: { target_type: "comment", target_id: comment.id, reason: "spam" }, headers: @headers, as: :json
    assert_response :created

    post "/v1/reports", params: { target_type: "comment", target_id: comment.id, reason: "spam" }, headers: sign_in(@luis), as: :json
    assert_response :unprocessable_entity, "no puedes reportarte a ti mismo"

    admin = User.create!(email: "boss@example.com", username: "boss", admin: true)
    admin_headers = sign_in(admin)
    get "/v1/admin/reports", headers: admin_headers
    item = response.parsed_body["items"].first
    assert_equal "comment", item["target_type"]
    assert_equal "Spam spam", item["target"]["body"]
    assert_equal @checkin.id, item["target"]["checkin_id"]

    post "/v1/admin/reports/#{Report.last.id}/review", params: { action: "remove" }, headers: admin_headers, as: :json
    assert_response :ok
    assert_not Comment.exists?(comment.id)

    comment = Comment.create!(checkin: @checkin, user: @luis, body: "Otra")
    report = Report.create!(reporter: @rafa, target: comment, reason: "ofensivo")
    post "/v1/admin/reports/#{report.id}/review", params: { action: "ban" }, headers: admin_headers, as: :json
    assert @luis.reload.banned?
  end

  test "rate limit de 30 comentarios en 10 minutos" do
    30.times { post "/v1/checkins/#{@checkin.id}/comments", params: { body: "x" }, headers: @headers, as: :json }
    assert_response :created
    post "/v1/checkins/#{@checkin.id}/comments", params: { body: "x" }, headers: @headers, as: :json
    assert_response :too_many_requests
  end
end
