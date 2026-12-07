require "test_helper"

class SuggestionsTest < ActionDispatch::IntegrationTest
  setup do
    @rafa = create_user
    @h = sign_in(@rafa)
    @tj = create_cafe(name: "Tijuana", place_id: "tj")
    @lejos = create_cafe(name: "CDMX", place_id: "cdmx", lat: 19.43, lng: -99.13)
  end

  def user(name)
    create_user(email: "#{name}@example.com", username: name)
  end

  def follow(a, b) = Follow.create!(follower: a, followed: b)

  def suggestions(params = {})
    get "/v1/suggestions", params: params, headers: @h
    assert_response :ok
    response.parsed_body["items"]
  end

  test "pide sesión" do
    get "/v1/suggestions"
    assert_response :unauthorized
    post "/v1/suggestions/ana/dismiss"
    assert_response :unauthorized
  end

  test "razones en orden de peso, una por persona, con mutuals" do
    ana, beto, caro, dani, eli, fer = %w[ana beto caro dani eli fer].map { user(_1) }
    follow(@rafa, ana)
    follow(@rafa, beto)
    follow(ana, caro)
    follow(beto, caro)
    follow(ana, dani)
    Checkin.create!(user: @rafa, cafe: @tj, rating: 4)
    Checkin.create!(user: dani, cafe: @tj, rating: 4) # también same_places: gana friends_of_friends
    Checkin.create!(user: eli, cafe: @tj, rating: 5)
    Checkin.create!(user: fer, cafe: @lejos, rating: 5)
    follow(eli, fer)

    items = suggestions
    by_name = items.index_by { _1["user"]["username"] }
    assert_equal %w[caro dani eli fer], items.map { _1["user"]["username"] }
    assert_equal "friends_of_friends", by_name["caro"]["reason"]
    assert_equal 2, by_name["caro"]["mutuals_count"]
    assert_equal %w[ana beto].sort, by_name["caro"]["mutuals"].map { _1["username"] }.sort
    assert_equal %w[id username display_name avatar_url].sort, by_name["caro"]["mutuals"].first.keys.sort
    assert_equal "friends_of_friends", by_name["dani"]["reason"]
    assert_equal 1, by_name["dani"]["mutuals_count"]
    assert_equal "same_places", by_name["eli"]["reason"]
    assert_equal 0, by_name["eli"]["mutuals_count"]
    assert_equal [], by_name["eli"]["mutuals"]
    assert_equal "popular", by_name["fer"]["reason"]
    assert_equal false, by_name["caro"]["user"]["following"]
    assert by_name["caro"]["user"].key?("followers_count")

    assert_equal 1, suggestions(limit: 1).size
  end

  test "nearby: por lat/lng o por tu última calificación, solo últimos 60 días" do
    cerca = user("cerca")
    viejo = user("viejo")
    otro = create_cafe(name: "Rosarito", place_id: "ros", lat: 32.36, lng: -117.05)
    Checkin.create!(user: cerca, cafe: otro, rating: 4)
    Checkin.create!(user: viejo, cafe: otro, rating: 4).update_columns(created_at: 70.days.ago)

    reasons = suggestions(lat: 32.5, lng: -117.0).to_h { [ _1["user"]["username"], _1["reason"] ] }
    assert_equal "nearby", reasons["cerca"]
    assert_equal "popular", reasons["viejo"]

    Rails.cache.clear
    reasons = suggestions.to_h { [ _1["user"]["username"], _1["reason"] ] }
    assert_equal "popular", reasons["cerca"], "sin lat/lng ni calificaciones tuyas no hay cerca"

    Checkin.create!(user: @rafa, cafe: @lejos, rating: 3)
    Checkin.create!(user: @rafa, cafe: @tj, rating: 3)
    Rails.cache.clear
    reasons = suggestions.to_h { [ _1["user"]["username"], _1["reason"] ] }
    assert_equal "nearby", reasons["cerca"], "centro = tu última calificación"
  end

  test "excluye: tú, a quien sigues, bloqueos en ambos sentidos, suspendidos, sin username y descartados" do
    sigo, bloqueado, me_bloqueo, baneado, _okay = %w[sigo bloqueado mebloqueo baneado okay].map { user(_1) }
    create_user(email: "sinnombre@example.com", username: nil)
    follow(@rafa, sigo)
    Block.create!(blocker: @rafa, blocked: bloqueado)
    Block.create!(blocker: me_bloqueo, blocked: @rafa)
    baneado.ban!
    follow(sigo, bloqueado)
    follow(sigo, baneado)

    assert_equal [ "okay" ], suggestions.map { _1["user"]["username"] }

    post "/v1/suggestions/okay/dismiss", headers: @h
    assert_response :ok
    assert_equal({ "ok" => true }, response.parsed_body)
    assert_equal [], suggestions, "descartar lo saca aunque la lista esté en caché"
    post "/v1/suggestions/okay/dismiss", headers: @h
    assert_response :ok
    assert_equal 1, SuggestionDismissal.count

    SuggestionDismissal.update_all(created_at: 91.days.ago)
    assert_equal [ "okay" ], suggestions.map { _1["user"]["username"] }, "a los 90 días vuelve"

    post "/v1/users/okay/follow", headers: @h
    assert_equal [], suggestions, "seguir lo saca al instante"

    post "/v1/suggestions/nadie/dismiss", headers: @h
    assert_response :not_found
  end

  test "los mutuals no incluyen bloqueados ni suspendidos" do
    ana, beto, caro = %w[ana beto caro].map { user(_1) }
    follow(@rafa, ana)
    follow(@rafa, beto)
    follow(ana, caro)
    follow(beto, caro)
    beto.ban!
    item = suggestions.find { _1["user"]["username"] == "caro" }
    assert_equal 1, item["mutuals_count"]
    assert_equal [ "ana" ], item["mutuals"].map { _1["username"] }
  end
end
