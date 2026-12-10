require "test_helper"

# URLs públicas sin ids de la base: el lugar por slug y la calificación por public_id.
class PublicIdsTest < ActionDispatch::IntegrationTest
  test "el lugar tiene un slug legible y único" do
    a = Cafe.create!(name: "Praga Café", lat: 32.5, lng: -117.0, city: "tijuana", city_name: "Tijuana")
    b = Cafe.create!(name: "Praga Café", lat: 32.6, lng: -117.0, city: "tijuana", city_name: "Tijuana")
    assert_equal "praga-cafe-tijuana", a.slug
    assert_equal "praga-cafe-tijuana-2", b.slug

    a.update!(name: "Praga Café Centro")
    assert_equal "praga-cafe-tijuana", a.reload.slug
  end

  test "un nombre de puros números no se confunde con un id" do
    assert_equal "lugar-123", Cafe.slug_base("123")
    assert_equal "lugar", Cafe.slug_base("☕")
  end

  test "GET /v1/cafes acepta el slug o el id y regresa el slug" do
    cafe = Cafe.create!(name: "El Tostador", lat: 32.5, lng: -117.0, city: "tijuana", city_name: "Tijuana")

    get "/v1/cafes/#{cafe.slug}"
    assert_response :ok
    assert_equal cafe.slug, response.parsed_body["slug"]

    get "/v1/cafes/#{cafe.id}"
    assert_response :ok
    assert_equal cafe.slug, response.parsed_body["slug"]

    get "/v1/cafes/#{cafe.slug}/checkins"
    assert_response :ok

    get "/v1/cafes/no-existe"
    assert_response :not_found
  end

  test "la calificación tiene un public_id opaco y se abre con él" do
    cafe = Cafe.create!(name: "El Tostador", lat: 32.5, lng: -117.0, city: "tijuana")
    user = User.create!(email: "pid@example.com", username: "pid")
    checkin = user.checkins.create!(cafe: cafe, rating: 4.5)

    assert_match(/\A[1-9A-HJ-NP-Za-km-z]{10}\z/, checkin.public_id)

    get "/v1/checkins/#{checkin.public_id}"
    assert_response :ok
    assert_equal checkin.public_id, response.parsed_body["public_id"]
    assert_equal cafe.slug, response.parsed_body["cafe"]["slug"]

    get "/v1/checkins/#{checkin.id}"
    assert_response :ok
  end

  test "compartir y abrir chats por @usuario, sin ids de usuario" do
    cafe = Cafe.create!(name: "El Tostador", lat: 32.5, lng: -117.0, city: "tijuana")
    rafa = User.create!(email: "rafa-pid@example.com", username: "rafapid")
    ana = User.create!(email: "ana-pid@example.com", username: "anapid")
    checkin = rafa.checkins.create!(cafe: cafe, rating: 4)

    post "/v1/checkins/#{checkin.public_id}/share", params: { usernames: [ "@AnaPid" ] }, headers: sign_in(rafa), as: :json
    assert_response :created
    assert_equal 1, response.parsed_body["conversation_ids"].size

    post "/v1/checkins/#{checkin.public_id}/share", params: { usernames: [ "nadie" ] }, headers: sign_in(rafa), as: :json
    assert_response :unprocessable_entity

    post "/v1/conversations", params: { usernames: [ "anapid" ] }, headers: sign_in(rafa), as: :json
    assert_response :ok
  end
end
