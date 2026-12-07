require "test_helper"

class HighlightsTest < ActionDispatch::IntegrationTest
  setup do
    @rafa = create_user
    @ana = create_user(email: "ana@example.com", username: "ana")
    @beto = create_user(email: "beto@example.com", username: "beto")
    @rafa_h = sign_in(@rafa)
    @ana_h = sign_in(@ana)
    @beto_h = sign_in(@beto)
  end

  def blob(content_type: "image/jpeg", filename: "foto.jpg")
    ActiveStorage::Blob.create_and_upload!(io: StringIO.new("fake"), filename: filename, content_type: content_type)
  end

  def story_of(user, **attrs)
    Story.create!({ user: user, media_type: "photo", media: blob.signed_id }.merge(attrs))
  end

  def highlight_of(user, stories, title: "Cafés")
    Highlight.create_for!(user, title: title, story_ids: stories.map(&:id))
  end

  test "todo pide sesión" do
    highlight = highlight_of(@ana, [ story_of(@ana) ])
    get "/v1/users/ana/highlights"
    assert_response :unauthorized
    get "/v1/highlights/#{highlight.id}"
    assert_response :unauthorized
    post "/v1/highlights", params: { title: "x", story_ids: [ 1 ] }, as: :json
    assert_response :unauthorized
    patch "/v1/highlights/#{highlight.id}", params: { title: "x" }, as: :json
    assert_response :unauthorized
    patch "/v1/me/highlights/order", params: { ids: [ highlight.id ] }, as: :json
    assert_response :unauthorized
    delete "/v1/highlights/#{highlight.id}"
    assert_response :unauthorized
    assert Highlight.exists?(highlight.id)
  end

  test "crear con stories vivas y archivadas, portada por defecto la primera, y verla" do
    live = story_of(@rafa)
    old = story_of(@rafa)
    old.update_columns(expires_at: 3.days.ago)

    post "/v1/highlights", params: { title: "  Mis  cafés ", story_ids: [ old.id, live.id, old.id ] }, headers: @rafa_h, as: :json
    assert_response :created
    body = response.parsed_body
    assert_equal "Mis cafés", body["title"]
    assert_equal 2, body["stories_count"]
    assert_equal old.id, body["cover_story_id"]
    assert body["cover_url"].present?
    assert body["updated_at"].present?
    id = body["id"]

    get "/v1/highlights/#{id}", headers: @ana_h
    assert_response :ok
    body = response.parsed_body
    assert_equal id, body["highlight"]["id"]
    assert_equal [ old.id, live.id ], body["stories"].map { _1["id"] }
    assert_equal [ true, false ], body["stories"].map { _1["expired"] }
    assert_not body["stories"].first.key?("views_count"), "views_count solo para el autor"
    assert_not body["stories"].first.key?("highlight_ids"), "highlight_ids solo para el autor"

    other = highlight_of(@rafa, [ old ], title: "Otra").id
    get "/v1/highlights/#{id}", headers: @rafa_h
    assert_equal [ id, other ], response.parsed_body["stories"].first["highlight_ids"]
    assert_equal [ id ], response.parsed_body["stories"].last["highlight_ids"]
    assert_equal 0, StoryView.count, "ver desde una destacada no cuenta como vista"

    get "/v1/stories/#{live.id}", headers: @rafa_h
    assert_equal [ id ], response.parsed_body["highlight_ids"]
    get "/v1/me/stories/archive", headers: @rafa_h
    assert_equal [ id, other ], response.parsed_body["items"].first["highlight_ids"]
    get "/v1/stories", headers: @rafa_h
    assert_equal [ id ], response.parsed_body["items"].first["stories"].first["highlight_ids"]
  end

  test "crear: portada elegida, validaciones y stories ajenas → 422" do
    a = story_of(@rafa)
    b = story_of(@rafa)
    post "/v1/highlights", params: { title: "Latte", story_ids: [ a.id, b.id ], cover_story_id: b.id }, headers: @rafa_h, as: :json
    assert_response :created
    assert_equal b.id, response.parsed_body["cover_story_id"]

    post "/v1/highlights", params: { title: "Robo", story_ids: [ a.id, story_of(@ana).id ] }, headers: @rafa_h, as: :json
    assert_response :unprocessable_entity
    assert_equal "Solo puedes destacar tus propias stories", response.parsed_body["error"]

    post "/v1/highlights", params: { title: "Vacía", story_ids: [] }, headers: @rafa_h, as: :json
    assert_response :unprocessable_entity
    post "/v1/highlights", params: { title: "", story_ids: [ a.id ] }, headers: @rafa_h, as: :json
    assert_response :unprocessable_entity
    post "/v1/highlights", params: { title: "x" * 31, story_ids: [ a.id ] }, headers: @rafa_h, as: :json
    assert_response :unprocessable_entity
    post "/v1/highlights", params: { title: "Mala portada", story_ids: [ a.id ], cover_story_id: b.id }, headers: @rafa_h, as: :json
    assert_response :unprocessable_entity
    assert_equal 1, @rafa.highlights.count, "todo o nada"
  end

  test "límites: 50 destacadas por usuario y 100 stories por destacada" do
    story = story_of(@rafa)
    50.times { highlight_of(@rafa, [ story ], title: "H#{_1}") }
    post "/v1/highlights", params: { title: "Una más", story_ids: [ story.id ] }, headers: @rafa_h, as: :json
    assert_response :unprocessable_entity
    assert_equal "Puedes tener hasta 50 destacadas", response.parsed_body["error"]

    @rafa.highlights.delete_all
    stories = Array.new(101) { story_of(@rafa) }
    post "/v1/highlights", params: { title: "Muchas", story_ids: stories.map(&:id) }, headers: @rafa_h, as: :json
    assert_response :unprocessable_entity
    assert_equal "Una destacada puede tener hasta 100 stories", response.parsed_body["error"]

    highlight = highlight_of(@rafa, stories.first(100))
    patch "/v1/highlights/#{highlight.id}", params: { add_story_ids: [ stories.last.id ] }, headers: @rafa_h, as: :json
    assert_response :unprocessable_entity
    assert_equal 100, highlight.items.count
  end

  test "editar: renombrar, agregar, quitar, ordenar y portada" do
    a, b, c = Array.new(3) { story_of(@rafa) }
    highlight = highlight_of(@rafa, [ a, b ])

    patch "/v1/highlights/#{highlight.id}", params: { title: "Nuevo", add_story_ids: [ c.id, a.id ] }, headers: @rafa_h, as: :json
    assert_response :ok
    assert_equal "Nuevo", response.parsed_body["title"]
    assert_equal 3, response.parsed_body["stories_count"]
    assert_equal [ a.id, b.id, c.id ], highlight.reload.stories.map(&:id)

    patch "/v1/highlights/#{highlight.id}", params: { story_ids: [ c.id, b.id, a.id ], cover_story_id: b.id }, headers: @rafa_h, as: :json
    assert_response :ok
    assert_equal [ c.id, b.id, a.id ], highlight.reload.stories.map(&:id)
    assert_equal b.id, response.parsed_body["cover_story_id"]

    patch "/v1/highlights/#{highlight.id}", params: { remove_story_ids: [ b.id ] }, headers: @rafa_h, as: :json
    assert_response :ok
    assert_equal c.id, response.parsed_body["cover_story_id"], "quitar la portada pasa a la primera"
    assert_equal [ c.id, a.id ], highlight.reload.stories.map(&:id)

    patch "/v1/highlights/#{highlight.id}", params: { cover_story_id: b.id }, headers: @rafa_h, as: :json
    assert_response :unprocessable_entity
    patch "/v1/highlights/#{highlight.id}", params: { add_story_ids: [ story_of(@ana).id ] }, headers: @rafa_h, as: :json
    assert_response :unprocessable_entity

    patch "/v1/highlights/#{highlight.id}", params: { remove_story_ids: [ c.id, a.id ] }, headers: @rafa_h, as: :json
    assert_response :ok
    assert_equal 0, response.parsed_body["stories_count"]
    assert_nil response.parsed_body["cover_story_id"]
    assert Highlight.exists?(highlight.id), "una destacada vacía se queda"

    patch "/v1/highlights/#{highlight.id}", params: { title: "Robada" }, headers: @ana_h, as: :json
    assert_response :forbidden
  end

  test "lista del perfil por position; reordenar; las vacías solo para el autor" do
    s = story_of(@rafa)
    first = highlight_of(@rafa, [ s ], title: "Uno")
    second = highlight_of(@rafa, [ s ], title: "Dos")
    empty = highlight_of(@rafa, [ s ], title: "Vacía")
    empty.remove_stories!([ s.id ])

    get "/v1/users/rafa/highlights", headers: @rafa_h
    assert_response :ok
    assert_equal [ empty.id, second.id, first.id ], response.parsed_body["items"].map { _1["id"] }, "la nueva va primero"
    assert_equal %w[id title cover_story_id cover_url stories_count updated_at].sort, response.parsed_body["items"].first.keys.sort

    get "/v1/users/rafa/highlights", headers: @ana_h
    assert_equal [ second.id, first.id ], response.parsed_body["items"].map { _1["id"] }

    patch "/v1/me/highlights/order", params: { ids: [ first.id, second.id ] }, headers: @rafa_h, as: :json
    assert_response :ok
    assert_equal({ "ok" => true }, response.parsed_body)
    get "/v1/users/rafa/highlights", headers: @rafa_h
    assert_equal [ first.id, second.id, empty.id ], response.parsed_body["items"].map { _1["id"] }

    other = highlight_of(@ana, [ story_of(@ana) ])
    patch "/v1/me/highlights/order", params: { ids: [ other.id ] }, headers: @rafa_h, as: :json
    assert_response :unprocessable_entity
  end

  test "bloqueos y suspendidos ocultan (404)" do
    highlight = highlight_of(@ana, [ story_of(@ana) ])
    Block.create!(blocker: @ana, blocked: @rafa)
    get "/v1/users/ana/highlights", headers: @rafa_h
    assert_response :not_found
    get "/v1/highlights/#{highlight.id}", headers: @rafa_h
    assert_response :not_found
    Block.delete_all

    Block.create!(blocker: @rafa, blocked: @ana)
    get "/v1/highlights/#{highlight.id}", headers: @rafa_h
    assert_response :not_found
    Block.delete_all

    @ana.ban!
    get "/v1/users/ana/highlights", headers: @rafa_h
    assert_response :not_found
    get "/v1/highlights/#{highlight.id}", headers: @rafa_h
    assert_response :not_found

    get "/v1/highlights/0", headers: @rafa_h
    assert_response :not_found
  end

  test "borrar una story la quita de sus destacadas y mueve la portada" do
    a, b = story_of(@rafa), story_of(@rafa)
    highlight = highlight_of(@rafa, [ a, b ])
    assert_equal a.id, highlight.cover_story_id

    delete "/v1/stories/#{a.id}", headers: @rafa_h
    assert_response :no_content
    highlight.reload
    assert_equal b.id, highlight.cover_story_id
    assert_equal [ b.id ], highlight.stories.map(&:id)

    b.destroy!
    assert_nil highlight.reload.cover_story_id
    assert Highlight.exists?(highlight.id)
  end

  test "borrar: autor 204, otro 403, admin 204 con bitácora; las stories se quedan" do
    story = story_of(@ana)
    highlight = highlight_of(@ana, [ story ])
    delete "/v1/highlights/#{highlight.id}", headers: @rafa_h
    assert_response :forbidden

    delete "/v1/highlights/#{highlight.id}", headers: @ana_h
    assert_response :no_content
    assert_not Highlight.exists?(highlight.id)
    assert Story.exists?(story.id)

    @beto.update!(admin: true)
    h2 = highlight_of(@ana, [ story ], title: "Otra")
    delete "/v1/highlights/#{h2.id}", headers: @beto_h
    assert_response :no_content
    h3 = highlight_of(@ana, [ story ], title: "Tercera")
    delete "/v1/admin/highlights/#{h3.id}", headers: @rafa_h
    assert_response :forbidden
    delete "/v1/admin/highlights/#{h3.id}", headers: @beto_h
    assert_response :no_content
    assert_equal 2, AdminAction.where(action: "delete_highlight").count
    assert_equal({ "user_id" => @ana.id, "title" => "Tercera", "stories_count" => 1 }, AdminAction.last.details)
    assert Story.exists?(story.id)
  end

  test "borrar la cuenta borra sus destacadas" do
    highlight_of(@rafa, [ story_of(@rafa) ])
    @rafa.destroy_account!
    assert_equal 0, Highlight.count
    assert_equal 0, HighlightItem.count
  end

  test "superadmin: tabla de destacadas" do
    highlight_of(@ana, [ story_of(@ana), story_of(@ana) ], title: "Lattes")
    with_superadmin(@beto) do
      get "/v1/superadmin/highlights", headers: @beto_h
      assert_response :ok
      item = response.parsed_body["items"].sole
      assert_equal [ "ana", "Lattes", 2 ], [ item["user"]["username"], item["title"], item["stories_count"] ]
      get "/v1/superadmin/highlights", params: { q: "latt" }, headers: @beto_h
      assert_equal 1, response.parsed_body["items"].size
    end
  end

  def with_superadmin(user)
    old = ENV["SUPERADMIN_EMAILS"]
    ENV["SUPERADMIN_EMAILS"] = user.email
    yield
  ensure
    ENV["SUPERADMIN_EMAILS"] = old
  end
end
