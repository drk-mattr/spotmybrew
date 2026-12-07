require "test_helper"

# v9: lista de lugares para los avisos de cercanía de iOS.
class NearbyWatchlistTest < ActionDispatch::IntegrationTest
  HERE = { lat: 32.5149, lng: -117.0382 }.freeze

  setup do
    @rafa = create_user
    @h = sign_in(@rafa)
    @n = 0
  end

  def user(name) = create_user(email: "#{name}@example.com", username: name)

  # Lugar a ~`km` al norte de HERE.
  def place(name, km: 1)
    @n += 1
    Cafe.create!(name: name, google_place_id: "p#{@n}", lat: HERE[:lat] + km / 111.0, lng: HERE[:lng],
      city: "tijuana", city_name: "Tijuana", country_code: "MX")
  end

  def rate(cafe, *ratings)
    ratings.each_with_index { |r, i| Checkin.create!(user: user("r#{@n}x#{i}#{cafe.id}"), cafe: cafe, rating: r) }
    cafe.reload
  end

  def favorite(cafe) = Favorite.create!(user: @rafa, favoritable: cafe)

  def watchlist(params = HERE)
    get "/v1/nearby/watchlist", params: params, headers: @h
    assert_response :ok
    response.parsed_body
  end

  test "pide sesión y lat/lng" do
    get "/v1/nearby/watchlist", params: HERE
    assert_response :unauthorized
    get "/v1/nearby/watchlist", headers: @h
    assert_response :unprocessable_entity
    assert_equal I18n.t("api.lat_lng_required", locale: :es), response.parsed_body["error"]
    get "/v1/nearby/watchlist", params: { lat: 100, lng: 0 }, headers: @h
    assert_response :unprocessable_entity
    get "/v1/nearby/watchlist", params: { lat: "x", lng: "1" }, headers: @h
    assert_response :unprocessable_entity
  end

  test "forma de la respuesta" do
    cafe = rate(place("Fav"), 5, 4)
    favorite(cafe)
    body = watchlist
    assert_equal 3000, body["refresh_radius_m"]
    item = body["places"].sole
    assert_equal %w[cafe reason friend friend_checkin_at radius_m].sort, item.keys.sort
    assert_equal %w[id name kind lat lng rating city_name].sort, item["cafe"].keys.sort
    assert_equal({ "id" => cafe.id, "name" => "Fav", "kind" => "coffee", "lat" => cafe.lat.to_f, "lng" => cafe.lng.to_f,
      "rating" => 4.5, "city_name" => "Tijuana" }, item["cafe"])
    assert_equal "favorite", item["reason"]
    assert_nil item["friend"]
    assert_nil item["friend_checkin_at"]
    assert_equal 150, item["radius_m"]
  end

  test "favoritos a ≤ 10 km, el más cercano primero; los de bebidas no cuentan" do
    lejos = place("Lejos", km: 9)
    cerca = place("Cerca", km: 2)
    fuera = place("Fuera", km: 12)
    [ lejos, cerca, fuera ].each { favorite(_1) }
    drink_place = place("Con bebida")
    Favorite.create!(user: @rafa, favoritable: Drink.create!(cafe: drink_place, name: "Latte"))
    assert_equal %w[Cerca Lejos], watchlist["places"].map { _1["cafe"]["name"] }
  end

  test "friend: alguien que sigues calificó en 14 días a ≤ 10 km; el más reciente" do
    ana = user("ana")
    beto = user("beto")
    nadie = user("nadie")
    [ ana, beto ].each { Follow.create!(follower: @rafa, followed: _1) }
    cafe = place("Amigos", km: 3)
    viejo = place("Viejo")
    fuera = place("Fuera", km: 15)
    Checkin.create!(user: ana, cafe: cafe, rating: 4, created_at: 3.days.ago)
    reciente = Checkin.create!(user: beto, cafe: cafe, rating: 5, created_at: 1.day.ago)
    Checkin.create!(user: ana, cafe: viejo, rating: 4, created_at: 15.days.ago)
    Checkin.create!(user: ana, cafe: fuera, rating: 4)
    Checkin.create!(user: nadie, cafe: place("No lo sigo"), rating: 2)

    item = watchlist["places"].sole
    assert_equal "Amigos", item["cafe"]["name"]
    assert_equal "friend", item["reason"]
    assert_equal({ "id" => beto.id, "username" => "beto", "display_name" => beto.display_name, "avatar_url" => nil }, item["friend"])
    assert_equal reciente.created_at.iso8601, item["friend_checkin_at"]
  end

  test "top: ≥ 4.3 con ≥ 3 calificaciones a ≤ 5 km, que no has calificado" do
    rate(place("Top"), 5, 4.5, 4.5)
    rate(place("Pocas"), 5, 5)
    rate(place("Bajo"), 4, 4, 4.5)
    rate(place("Lejos", km: 6), 5, 5, 5)
    ya = rate(place("Ya califiqué"), 5, 5, 5)
    Checkin.create!(user: @rafa, cafe: ya, rating: 4)
    ya.update_columns(rating_avg: 4.75)
    assert_equal %w[Top], watchlist["places"].map { _1["cafe"]["name"] }
    assert_equal "top", watchlist["places"].first["reason"]
  end

  test "orden de razones y sin repetir lugar (gana la de más peso)" do
    ana = user("ana")
    Follow.create!(follower: @rafa, followed: ana)
    top = rate(place("Top", km: 0.1), 5, 5, 5)
    amigo = rate(place("Amigo", km: 0.2), 5, 5, 5)
    fav = rate(place("Fav", km: 4), 5, 5, 5)
    favorite(fav)
    Checkin.create!(user: ana, cafe: fav, rating: 5)
    Checkin.create!(user: ana, cafe: amigo, rating: 5)

    places = watchlist["places"]
    assert_equal [ [ "Fav", "favorite" ], [ "Amigo", "friend" ], [ "Top", "top" ] ], places.map { [ _1["cafe"]["name"], _1["reason"] ] }
    assert_nil places.first["friend"], "favorito le gana a friend aunque un amigo calificó"
    assert_equal top.id, places.last["cafe"]["id"]
  end

  test "máximo 19 lugares" do
    25.times { |i| favorite(place("F#{i}", km: 0.1 * (i + 1))) }
    places = watchlist["places"]
    assert_equal 19, places.size
    assert_equal (0...19).map { "F#{_1}" }, places.map { _1["cafe"]["name"] }
  end

  test "excluye bloqueos en ambos sentidos, suspendidos y lugares borrados" do
    ana, beto, caro = %w[ana beto caro].map { user(_1) }
    [ ana, beto, caro ].each { Follow.create!(follower: @rafa, followed: _1) }
    a = place("De Ana")
    b = place("De Beto")
    c = place("De Caro")
    Checkin.create!(user: ana, cafe: a, rating: 5)
    Checkin.create!(user: beto, cafe: b, rating: 5)
    Checkin.create!(user: caro, cafe: c, rating: 5)
    borrado = place("Borrado")
    favorite(borrado)
    assert_equal 4, watchlist["places"].size

    Block.create!(blocker: @rafa, blocked: ana)
    Block.create!(blocker: beto, blocked: @rafa)
    caro.update!(banned_at: Time.current)
    borrado.destroy_with_content!
    assert_equal [], watchlist["places"]
  end

  test "lat/lng no salen en los logs" do
    filter = ActiveSupport::ParameterFilter.new(Rails.application.config.filter_parameters)
    filtered = filter.filter("lat" => "32.51", "lng" => "-117.04", "latest" => "x", "kind" => "coffee")
    assert_equal({ "lat" => "[FILTERED]", "lng" => "[FILTERED]", "latest" => "x", "kind" => "coffee" }, filtered)
  end

  test "push.nearby viene apagado, se sincroniza y no manda pushes" do
    get "/v1/me/settings", headers: @h
    assert_equal false, response.parsed_body["push"]["nearby"]
    assert_equal true, response.parsed_body["push"]["follow"]
    patch "/v1/me/settings", params: { push: { nearby: true } }, headers: @h, as: :json
    assert_response :ok
    assert_equal true, response.parsed_body["push"]["nearby"]
    get "/v1/me/settings", headers: sign_in(@rafa)
    assert_equal true, response.parsed_body["push"]["nearby"]
    patch "/v1/me/settings", params: { push: { nearby: false } }, headers: @h, as: :json
    assert_equal false, @rafa.reload.push_preferences["nearby"]
  end
end
