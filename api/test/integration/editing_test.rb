require "test_helper"

# Contrato v12: editar comentarios, calificaciones y lugares, varias fotos, borrar avisos y foto de perfil grande.
class EditingTest < ActionDispatch::IntegrationTest
  setup do
    @rafa = create_user
    @ana = create_user(email: "ana@example.com", username: "ana")
    @luis = create_user(email: "luis@example.com", username: "luis")
    @cafe = create_cafe
    @checkin = Checkin.create!(user: @rafa, cafe: @cafe, rating: 4, drink: "Latte", note: "Rico")
    @rafa_h = sign_in(@rafa)
    @ana_h = sign_in(@ana)
  end

  def blob(type = "image/jpeg", name = "a.jpg")
    ActiveStorage::Blob.create_and_upload!(io: StringIO.new("x"), filename: name, content_type: type, identify: false)
  end

  def edit(headers = @rafa_h, **params)
    patch "/v1/checkins/#{@checkin.id}", params: params, headers: headers, as: :json
  end

  test "editar mi comentario: texto, edited_at y solo avisa menciones nuevas" do
    comment = @checkin.comments.create!(user: @ana, body: "Va @luis")
    assert_equal 1, @luis.notifications.count

    patch "/v1/comments/#{comment.id}", params: { body: " Vamos @luis " }, headers: @ana_h, as: :json
    assert_response :ok
    assert_equal "Vamos @luis", response.parsed_body["body"]
    assert response.parsed_body["edited_at"]
    assert_equal true, response.parsed_body["can_edit"]
    assert_equal 1, @luis.notifications.count
    assert_equal 1, @checkin.reload.comments_count

    patch "/v1/comments/#{comment.id}", params: { body: "Sin nadie" }, headers: @ana_h, as: :json
    assert_equal [], response.parsed_body["mentions"]

    patch "/v1/comments/#{comment.id}", params: { body: "  " }, headers: @ana_h, as: :json
    assert_response :unprocessable_entity
  end

  test "nadie más edita un comentario, ni el autor de la calificación ni un admin" do
    comment = @checkin.comments.create!(user: @ana, body: "Hola")
    patch "/v1/comments/#{comment.id}", params: { body: "x" }, headers: @rafa_h, as: :json
    assert_response :forbidden
    @luis.update!(admin: true)
    patch "/v1/comments/#{comment.id}", params: { body: "x" }, headers: sign_in(@luis), as: :json
    assert_response :forbidden
    patch "/v1/comments/#{comment.id}", params: { body: "x" }, as: :json
    assert_response :unauthorized
    assert_equal "Hola", comment.reload.body
    assert_nil comment.edited_at
  end

  test "editar mi calificación recalcula el lugar y las dos bebidas" do
    latte = @checkin.menu_drink
    edit(rating: 5, drink: "Mocha", note: "")
    assert_response :ok
    body = response.parsed_body["checkin"]
    assert_equal [ 5.0, "Mocha", nil ], body.values_at("rating", "drink", "note")
    assert body["edited_at"]
    assert_equal 5.0, @cafe.reload.rating_avg.to_f
    assert_equal 0, latte.reload.checkins_count
    assert_equal 1, @checkin.reload.menu_drink.checkins_count

    edit(drink: "")
    assert_nil response.parsed_body["checkin"]["drink"]
    assert_nil @checkin.reload.menu_drink

    edit(rating: 4.2)
    assert_response :unprocessable_entity
    edit(@ana_h, rating: 1)
    assert_response :not_found
  end

  test "guardar sin cambios no marca la calificación como editada" do
    edit(rating: 4, drink: "Latte", note: "Rico")
    assert_response :ok
    assert_nil response.parsed_body["checkin"]["edited_at"]
  end

  test "publicar con varias fotos; photo_url sigue siendo la primera" do
    blobs = Array.new(3) { blob }
    post "/v1/checkins", params: { cafe_id: @cafe.id, rating: 4, drink: "Mocha", photos: blobs.map(&:signed_id) }, headers: @rafa_h, as: :json
    assert_response :created
    body = response.parsed_body["checkin"]
    assert_equal 3, body["photos"].size
    assert_equal body["photo_url"], body["photos"].first["url"]
    assert_equal blobs.map(&:id), Checkin.last.photo_attachments.map(&:blob_id)
  end

  test "las apps anteriores siguen mandando photo" do
    post "/v1/checkins", params: { cafe_id: @cafe.id, rating: 4, drink: "Mocha", photo: blob.signed_id }, headers: @rafa_h, as: :json
    assert_response :created
    assert_equal 1, response.parsed_body["checkin"]["photos"].size
  end

  test "máximo de fotos, tipo y firma inválida" do
    edit(photos: Array.new(7) { blob.signed_id })
    assert_response :unprocessable_entity
    assert_match "6 fotos", response.parsed_body["error"]
    edit(photos: [ blob.signed_id, blob("video/mp4", "v.mp4").signed_id ])
    assert_response :unprocessable_entity
    edit(photos: [ "no-es-una-firma" ])
    assert_response :unprocessable_entity
    assert_equal 0, @checkin.reload.photo_attachments.size
  end

  test "agregar, quitar la portada y quitar todas las fotos" do
    a, b, c = Array.new(3) { blob }
    edit(photos: [ a.signed_id, b.signed_id ])
    ids = response.parsed_body["checkin"]["photos"].map { _1["id"] }
    assert response.parsed_body["checkin"]["edited_at"]

    # Se va la portada: la segunda pasa a serlo, con una nueva al final.
    perform_enqueued_jobs { edit(photos: [ ids.last, c.signed_id ]) }
    assert_response :ok
    assert_equal [ b.id, c.id ], Checkin.find(@checkin.id).photo_attachments.map(&:blob_id)
    assert_not ActiveStorage::Blob.exists?(a.id)
    assert ActiveStorage::Blob.exists?(b.id)

    edit(photos: [])
    assert_equal [], response.parsed_body["checkin"]["photos"]
    assert_nil response.parsed_body["checkin"]["photo_url"]
  end

  test "el id de una foto de otra calificación no sirve" do
    other = Checkin.create!(user: @ana, cafe: @cafe, rating: 3)
    other.photo.attach(blob)
    edit(photos: [ other.photo.attachment.id.to_s ])
    assert_response :unprocessable_entity
  end

  test "edita el lugar quien lo dio de alta a mano, mientras no tenga dueño" do
    mine = Cafe.create!(name: "Barra", lat: 32.5, lng: -117.0, city: "tijuana", created_by: @rafa)
    get "/v1/cafes/#{mine.id}", headers: @rafa_h
    assert_equal true, response.parsed_body["can_edit"]
    assert_no_difference -> { AdminAction.count } do
      patch "/v1/cafes/#{mine.id}", params: { name: "Barra Norte" }, headers: @rafa_h, as: :json
    end
    assert_response :ok
    patch "/v1/cafes/#{mine.id}", params: { name: "x" }, headers: @ana_h, as: :json
    assert_response :forbidden

    mine.update!(owner: @ana)
    patch "/v1/cafes/#{mine.id}", params: { name: "x" }, headers: @rafa_h, as: :json
    assert_response :forbidden
  end

  test "ser el primero en calificar un lugar de Google no da permiso de editarlo" do
    @cafe.update!(created_by: @rafa)
    patch "/v1/cafes/#{@cafe.id}", params: { name: "x" }, headers: @rafa_h, as: :json
    assert_response :forbidden
  end

  test "borrar un aviso, todos hasta uno y solo los míos" do
    a, b, c = [ @ana, @luis, @ana ].each_with_index.map { |actor, i| Notification.create!(recipient: @rafa, actor: actor, kind: i == 2 ? "like" : "follow") }
    foreign = Notification.create!(recipient: @ana, actor: @rafa, kind: "follow")

    delete "/v1/notifications/#{a.id}", headers: @rafa_h
    assert_equal 2, response.parsed_body["unread_count"]
    delete "/v1/notifications/#{foreign.id}", headers: @rafa_h
    assert_response :not_found

    delete "/v1/notifications?up_to=#{b.id}", headers: @rafa_h
    assert_equal [ c.id ], @rafa.notifications.ids
    delete "/v1/notifications", headers: @rafa_h
    assert_equal({ "unread_count" => 0 }, response.parsed_body)
    assert Notification.exists?(foreign.id)
  end

  test "el perfil trae la foto grande" do
    @ana.avatar.attach(blob)
    get "/v1/users/ana"
    user = response.parsed_body["user"] || response.parsed_body
    assert user["avatar_full_url"].present?
    assert_not_equal user["avatar_url"], user["avatar_full_url"]
  end
end
