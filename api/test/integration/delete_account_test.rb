require "test_helper"

class DeleteAccountTest < ActionDispatch::IntegrationTest
  setup do
    @rafa = create_user
    @ana = create_user(email: "ana@example.com", username: "ana")
    @cafe = create_cafe
    @otro = create_cafe(name: "Otro", place_id: "place_otro")
    @headers = sign_in(@rafa)
  end

  def photo_blob
    ActiveStorage::Blob.create_and_upload!(io: StringIO.new("fake"), filename: "foto.jpg", content_type: "image/jpeg")
  end

  test "pide sesión" do
    delete "/v1/me", params: { confirm: "ELIMINAR" }, as: :json
    assert_response :unauthorized
  end

  test "pide escribir ELIMINAR" do
    delete "/v1/me", headers: @headers, as: :json
    assert_response :unprocessable_entity
    delete "/v1/me", params: { confirm: "eliminar" }, headers: @headers, as: :json
    assert_response :unprocessable_entity
    assert User.exists?(@rafa.id)
  end

  test "borra la cuenta y todo lo suyo, y deja bien los promedios" do
    Checkin.create!(user: @rafa, cafe: @cafe, rating: 1, drink: "Latte", photo: photo_blob.signed_id)
    Checkin.create!(user: @rafa, cafe: @otro, rating: 2)
    Checkin.create!(user: @ana, cafe: @cafe, rating: 5, drink: "Latte")
    Follow.create!(follower: @rafa, followed: @ana)
    Follow.create!(follower: @ana, followed: @rafa)
    LoginCode.issue!("rafa@example.com")
    LoginCode.issue!("ana@example.com")
    added = Cafe.create!(name: "Nuevo", lat: 32.5, lng: -117.0, city: "tijuana", created_by: @rafa)
    menu = Drink.find_or_add!(@otro, "Cold brew", user: @rafa)
    @rafa.update!(avatar: photo_blob.signed_id)
    latte = @cafe.drinks.find_by!(normalized_name: "latte")
    assert_equal 2, latte.reload.checkins_count

    assert_enqueued_jobs 2, only: ActiveStorage::PurgeJob do
      delete "/v1/me", params: { confirm: "ELIMINAR" }, headers: @headers, as: :json
    end
    assert_response :no_content

    refute User.exists?(@rafa.id)
    assert_equal 0, Session.where(user_id: @rafa.id).count
    assert_equal 0, Checkin.where(user_id: @rafa.id).count
    assert_equal 0, Follow.where(follower_id: @rafa.id).or(Follow.where(followed_id: @rafa.id)).count
    assert_equal 0, Notification.where(actor_id: @rafa.id).or(Notification.where(recipient_id: @rafa.id)).count
    assert_equal 0, LoginCode.where(email: "rafa@example.com").count
    assert_equal 1, LoginCode.where(email: "ana@example.com").count

    assert_nil added.reload.created_by_id
    assert_nil menu.reload.created_by_id

    @cafe.reload
    assert_equal 1, @cafe.checkins_count
    assert_equal 5.0, @cafe.rating_avg.to_f
    @otro.reload
    assert_equal 0, @otro.checkins_count
    assert_nil @otro.rating_avg
    assert_nil @otro.score
    assert_equal 1, latte.reload.checkins_count
    assert_equal 5.0, latte.rating_avg.to_f

    get "/v1/me", headers: @headers
    assert_response :unauthorized
  end
end
