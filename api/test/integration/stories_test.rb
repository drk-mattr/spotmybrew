require "test_helper"

class StoriesTest < ActionDispatch::IntegrationTest
  include ActiveJob::TestHelper

  setup do
    @rafa = create_user
    @ana = create_user(email: "ana@example.com", username: "ana")
    @beto = create_user(email: "beto@example.com", username: "beto")
    @lejos = create_user(email: "lejos@example.com", username: "lejos")
    @rafa_h = sign_in(@rafa)
    @ana_h = sign_in(@ana)
    @beto_h = sign_in(@beto)
    @cafe = create_cafe(name: "Café X")
    Follow.create!(follower: @rafa, followed: @ana)
  end

  def blob(content_type: "image/jpeg", filename: "foto.jpg")
    ActiveStorage::Blob.create_and_upload!(io: StringIO.new("fake"), filename: filename, content_type: content_type)
  end

  def story_of(user, **attrs)
    Story.create!({ user: user, media_type: "photo", media: blob.signed_id }.merge(attrs))
  end

  test "todo /v1/stories pide sesión" do
    story = story_of(@ana)
    get "/v1/stories"
    assert_response :unauthorized
    get "/v1/users/ana/stories"
    assert_response :unauthorized
    post "/v1/stories", params: { media_type: "photo" }, as: :json
    assert_response :unauthorized
    post "/v1/stories/#{story.id}/view"
    assert_response :unauthorized
    get "/v1/stories/#{story.id}/viewers"
    assert_response :unauthorized
  end

  test "publicar foto y video (con validaciones)" do
    post "/v1/stories", params: { media: blob.signed_id, media_type: "photo", caption: " ¡Buen día! ", cafe_id: @cafe.id, drink: "Latte" },
      headers: @rafa_h, as: :json
    assert_response :created
    body = response.parsed_body
    assert_equal "photo", body["media_type"]
    assert_equal "¡Buen día!", body["caption"]
    assert_equal({ "id" => @cafe.id, "name" => "Café X", "kind" => "coffee" }, body["cafe"])
    assert_equal "Latte", body["drink"]
    assert body["media_url"].present?
    assert_equal 0, body["views_count"]
    assert_in_delta 24.hours.from_now, Time.zone.parse(body["expires_at"]), 5

    post "/v1/stories", params: { media: blob(content_type: "video/quicktime", filename: "v.mov").signed_id, media_type: "video",
      poster: blob.signed_id, duration_ms: 15_000 }, headers: @rafa_h, as: :json
    assert_response :created
    assert response.parsed_body["poster_url"].present?

    post "/v1/stories", params: { media: blob(content_type: "video/mp4").signed_id, media_type: "video", duration_ms: 31_000 },
      headers: @rafa_h, as: :json
    assert_response :unprocessable_entity
    post "/v1/stories", params: { media: blob(content_type: "video/mp4").signed_id, media_type: "video" }, headers: @rafa_h, as: :json
    assert_response :unprocessable_entity
    post "/v1/stories", params: { media: blob.signed_id, media_type: "video", duration_ms: 1000 }, headers: @rafa_h, as: :json
    assert_response :unprocessable_entity
    post "/v1/stories", params: { media: blob(content_type: "video/mp4").signed_id, media_type: "photo" }, headers: @rafa_h, as: :json
    assert_response :unprocessable_entity
    post "/v1/stories", params: { media_type: "gif" }, headers: @rafa_h, as: :json
    assert_response :unprocessable_entity
    assert_equal "media_type debe ser photo o video", response.parsed_body["error"]
    post "/v1/stories", params: { media: blob.signed_id, media_type: "photo", caption: "x" * 201 }, headers: @rafa_h, as: :json
    assert_response :unprocessable_entity

    assert_equal 2, StoryDailyStat.find_by(day: Time.current.to_date).stories
  end

  test "rail: tú primero, luego a quien sigues (no vistas primero), luego cerca; sin bloqueados ni suspendidos" do
    Follow.create!(follower: @rafa, followed: @beto)
    mine = story_of(@rafa)
    ana_story = story_of(@ana)
    beto_story = story_of(@beto)
    StoryView.create!(story: beto_story, user: @rafa, viewed_at: Time.current)
    otra_ciudad = create_cafe(name: "Lejos", place_id: "p_lejos", lat: 19.43, lng: -99.13)
    story_of(@lejos, cafe: otra_ciudad)
    cerca = create_user(email: "cerca@example.com", username: "cerca")
    Checkin.create!(user: cerca, cafe: @cafe, rating: 4)
    story_of(cerca)

    get "/v1/stories", params: { lat: 32.51, lng: -117.03 }, headers: @rafa_h
    assert_response :ok
    items = response.parsed_body["items"]
    assert_equal %w[rafa ana beto cerca], items.map { _1["user"]["username"] }
    assert_equal [ false, true, false, true ], items.map { _1["has_unseen"] }
    assert_equal [ mine.id ], items.first["stories"].map { _1["id"] }
    assert_equal 0, items.first["stories"].first["views_count"]
    assert_not items.second["stories"].first.key?("views_count")
    assert_equal [ false ], items.second["stories"].map { _1["viewed"] }
    assert_equal ana_story.id, items.second["stories"].first["id"]

    # Sin lat/lng no hay "cerca".
    get "/v1/stories", headers: @rafa_h
    assert_equal %w[rafa ana beto], response.parsed_body["items"].map { _1["user"]["username"] }

    Block.create!(blocker: @beto, blocked: @rafa)
    @ana.ban!
    get "/v1/stories", headers: @rafa_h
    assert_equal %w[rafa], response.parsed_body["items"].map { _1["user"]["username"] }
  end

  test "nada expirado se regresa nunca" do
    expired = story_of(@ana)
    expired.update_columns(expires_at: 1.minute.ago)
    live = story_of(@ana)

    get "/v1/stories", headers: @rafa_h
    assert_equal [ live.id ], response.parsed_body["items"].sole["stories"].map { _1["id"] }
    get "/v1/users/ana/stories", headers: @rafa_h
    assert_equal [ live.id ], response.parsed_body["items"].map { _1["id"] }
    post "/v1/stories/#{expired.id}/view", headers: @rafa_h
    assert_response :not_found
    post "/v1/stories/#{expired.id}/reply", params: { body: "x" }, headers: @rafa_h, as: :json
    assert_response :not_found
    get "/v1/stories/#{expired.id}/viewers", headers: @ana_h
    assert_response :not_found
  end

  test "purga: borra stories expiradas hace más de 24 h (con su media), salvo reportadas sin revisar" do
    old = story_of(@ana)
    old.update_columns(expires_at: 25.hours.ago)
    reported = story_of(@beto)
    Report.create!(reporter: @rafa, target: reported, reason: "spam")
    reported.update_columns(expires_at: 25.hours.ago)
    recent = story_of(@ana)
    recent.update_columns(expires_at: 1.hour.ago)
    StoryView.create!(story: old, user: @rafa, viewed_at: Time.current)

    assert_enqueued_jobs 1, only: ActiveStorage::PurgeJob do
      Story.purge_expired!
    end
    assert_not Story.exists?(old.id)
    assert Story.exists?(reported.id)
    assert Story.exists?(recent.id)
    assert_equal 0, StoryView.count
    assert_equal 1, StoryDailyStat.sole.views

    Story.purge_enqueued_at = nil
    assert_enqueued_jobs 1, only: StoryPurgeJob do
      get "/v1/stories", headers: @rafa_h
      get "/v1/stories", headers: @rafa_h
    end
  end

  test "ver (idempotente) y quién la vio (solo el autor)" do
    story = story_of(@ana)
    post "/v1/stories/#{story.id}/view", headers: @rafa_h
    assert_response :ok
    first = response.parsed_body["viewed_at"]
    post "/v1/stories/#{story.id}/view", headers: @rafa_h
    assert_equal first, response.parsed_body["viewed_at"]
    post "/v1/stories/#{story.id}/view", headers: @beto_h
    post "/v1/stories/#{story.id}/view", headers: @ana_h
    assert_equal 2, story.reload.views_count

    get "/v1/stories/#{story.id}/viewers", headers: @rafa_h
    assert_response :forbidden
    get "/v1/stories/#{story.id}/viewers", headers: @ana_h
    assert_response :ok
    body = response.parsed_body
    assert_equal 2, body["views_count"]
    assert_equal %w[beto rafa], body["items"].map { _1["user"]["username"] }
    assert_equal first, body["items"].last["viewed_at"]

    get "/v1/stories", headers: @rafa_h
    assert_equal [ true ], response.parsed_body["items"].first["stories"].map { _1["viewed"] }
    assert_equal false, response.parsed_body["items"].first["has_unseen"]
  end

  test "responder manda un DM story_reply al autor (con push de mensaje)" do
    Device.create!(user: @ana, token: "ana-ios", platform: "ios")
    story = story_of(@ana)
    assert_enqueued_jobs 1, only: MessagePushJob do
      post "/v1/stories/#{story.id}/reply", params: { body: "¡Qué rico!" }, headers: @rafa_h, as: :json
    end
    assert_response :created
    message = response.parsed_body
    assert_equal "story_reply", message["kind"]
    assert_equal story.id, message["story"]["id"]
    conversation = Conversation.find(message["conversation_id"])
    assert conversation.direct?
    assert_equal "@rafa respondió a tu story: ¡Qué rico!", MessageCopy.body(Message.find(message["id"]))

    post "/v1/stories/#{story.id}/reply", params: { body: "" }, headers: @rafa_h, as: :json
    assert_response :unprocessable_entity
    post "/v1/stories/#{story.id}/reply", params: { body: "yo" }, headers: @ana_h, as: :json
    assert_response :unprocessable_entity

    # Cuando expira, el mensaje se queda pero sin la story.
    story.update_columns(expires_at: 1.minute.ago)
    get "/v1/conversations/#{conversation.id}/messages", headers: @rafa_h
    assert_nil response.parsed_body["items"].first["story"]
  end

  test "borrar: autor o admin; bloqueados no la ven" do
    story = story_of(@ana)
    delete "/v1/stories/#{story.id}", headers: @rafa_h
    assert_response :forbidden
    admin = create_user(email: "admin@example.com", username: "admin")
    admin.update!(admin: true)
    delete "/v1/stories/#{story.id}", headers: sign_in(admin)
    assert_response :no_content
    assert_equal "delete_story", AdminAction.last.action

    story = story_of(@ana)
    Block.create!(blocker: @ana, blocked: @rafa)
    get "/v1/users/ana/stories", headers: @rafa_h
    assert_response :not_found
    post "/v1/stories/#{story.id}/view", headers: @rafa_h
    assert_response :not_found
    delete "/v1/stories/#{story.id}", headers: @ana_h
    assert_response :no_content
  end

  test "reportar una story: el admin ve su media y puede borrarla" do
    admin = create_user(email: "admin@example.com", username: "admin")
    admin.update!(admin: true)
    story = story_of(@ana, caption: "algo")
    post "/v1/reports", params: { target_type: "story", target_id: story.id, reason: "inapropiado" }, headers: @rafa_h, as: :json
    assert_response :created

    get "/v1/admin/reports", headers: sign_in(admin)
    item = response.parsed_body["items"].sole
    assert_equal "story", item["target_type"]
    assert item["target"]["media_url"].present?

    post "/v1/admin/reports/#{item['id']}/review", params: { action: "remove" }, headers: sign_in(admin), as: :json
    assert_not Story.exists?(story.id)
  end

  test "borrar cuenta borra sus stories y sus vistas" do
    story_of(@rafa)
    other = story_of(@ana)
    post "/v1/stories/#{other.id}/view", headers: @rafa_h
    assert_equal 1, other.reload.views_count
    delete "/v1/me", params: { confirm: "ELIMINAR" }, headers: @rafa_h, as: :json
    assert_response :no_content
    assert_equal 0, Story.where(user_id: @rafa.id).count
    assert_equal 0, other.reload.views_count
  end
end
