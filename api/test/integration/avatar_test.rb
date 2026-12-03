require "test_helper"

class AvatarTest < ActionDispatch::IntegrationTest
  setup do
    @rafa = create_user
    @headers = sign_in(@rafa)
  end

  def photo_blob
    ActiveStorage::Blob.create_and_upload!(io: StringIO.new("fake"), filename: "foto.jpg", content_type: "image/jpeg")
  end

  test "poner y quitar la foto de perfil" do
    patch "/v1/me", params: { avatar: photo_blob.signed_id }, headers: @headers, as: :json
    assert_response :success
    assert response.parsed_body["avatar_url"].present?

    patch "/v1/me", params: { display_name: "Rafa" }, headers: @headers, as: :json
    assert response.parsed_body["avatar_url"].present?, "sin avatar en el cuerpo no la quita"

    assert_enqueued_jobs 1, only: ActiveStorage::PurgeJob do
      patch "/v1/me", params: { avatar: nil }, headers: @headers, as: :json
    end
    assert_response :success
    assert_nil response.parsed_body["avatar_url"]
    refute @rafa.reload.avatar.attached?

    patch "/v1/me", params: { avatar: photo_blob.signed_id }, headers: @headers, as: :json
    patch "/v1/me", params: { remove_avatar: true }, headers: @headers, as: :json
    assert_response :success
    assert_nil response.parsed_body["avatar_url"]
  end

  test "solo imágenes" do
    blob = ActiveStorage::Blob.create_and_upload!(io: StringIO.new("x"), filename: "a.pdf", content_type: "application/pdf")
    patch "/v1/me", params: { avatar: blob.signed_id }, headers: @headers, as: :json
    assert_response :unprocessable_entity
  end
end
