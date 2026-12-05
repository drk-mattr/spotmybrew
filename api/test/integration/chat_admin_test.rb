require "test_helper"

class ChatAdminTest < ActionDispatch::IntegrationTest
  setup do
    @boss = create_user(email: "boss@example.com", username: "boss")
    @rafa = create_user
    @ana = create_user(email: "ana@example.com", username: "ana")
    @headers = sign_in(@boss)
  end

  def with_superadmin
    old = ENV["SUPERADMIN_EMAILS"]
    ENV["SUPERADMIN_EMAILS"] = "boss@example.com"
    yield
  ensure
    ENV["SUPERADMIN_EMAILS"] = old
  end

  test "superadmin: métricas y tablas sin contenido de mensajes; stories con media solo si están reportadas" do
    conversation = Conversation.direct_between!(@rafa, @ana)
    conversation.post!(@rafa, kind: "text", body: "secreto")
    blob = ActiveStorage::Blob.create_and_upload!(io: StringIO.new("x"), filename: "a.jpg", content_type: "image/jpeg")
    story = Story.create!(user: @ana, media_type: "photo", media: blob.signed_id, caption: "hola")
    blob2 = ActiveStorage::Blob.create_and_upload!(io: StringIO.new("y"), filename: "b.jpg", content_type: "image/jpeg")
    reported = Story.create!(user: @ana, media_type: "photo", media: blob2.signed_id)
    Report.create!(reporter: @rafa, target: reported, reason: "spam")

    with_superadmin do
      get "/v1/superadmin/overview", params: { days: 3 }, headers: @headers
      assert_response :ok
      totals = response.parsed_body["totals"]
      assert_equal [ 1, 0, 1, 2, 2 ], totals.values_at("conversations", "groups", "messages", "stories_live", "stories")
      today = response.parsed_body["series"].last
      assert_equal [ 1, 1, 2 ], today.values_at("messages", "conversations", "stories")

      get "/v1/superadmin/conversations", headers: @headers
      assert_response :ok
      row = response.parsed_body["items"].sole
      assert_equal [ "direct", 2, 1 ], row.values_at("kind", "members_count", "messages_count")
      assert_not_includes response.body, "secreto"

      get "/v1/superadmin/messages", headers: @headers
      assert_response :not_found

      get "/v1/superadmin/stories", headers: @headers
      rows = response.parsed_body["items"].index_by { _1["id"] }
      assert_nil rows[story.id]["media_url"]
      assert rows[reported.id]["media_url"].present?
      assert_equal 1, rows[reported.id]["reports_count"]
      assert_equal false, rows[story.id]["expired"]

      # Las archivadas (expiradas) siguen en la tabla, con `expired: true` y sin media si no están reportadas.
      story.update_columns(expires_at: 1.day.ago)
      reported.update_columns(expires_at: 1.day.ago)
      get "/v1/superadmin/stories", headers: @headers
      rows = response.parsed_body["items"].index_by { _1["id"] }
      assert_equal [ true, true ], rows.values_at(story.id, reported.id).map { _1["expired"] }
      assert_nil rows[story.id]["media_url"]
      assert rows[reported.id]["media_url"].present?
    end
  end
end
