require "test_helper"

class ForYouTest < ActionDispatch::IntegrationTest
  TJ = { lat: 32.51, lng: -117.03 }.freeze

  setup do
    @me = create_user(email: "me@example.com", username: "yo_mismo")
    @friend = create_user(email: "friend@example.com", username: "friend")    # follow mutuo
    @followed = create_user(email: "followed@example.com", username: "followed") # solo yo lo sigo
    @stranger = create_user(email: "stranger@example.com", username: "stranger")
    @far = create_user(email: "far@example.com", username: "far")
    Follow.create!(follower: @me, followed: @friend)
    Follow.create!(follower: @friend, followed: @me)
    Follow.create!(follower: @me, followed: @followed)

    @tj = create_cafe(name: "Café TJ", place_id: "tj")
    @phx = Cafe.create!(name: "Phoenix Roasters", google_place_id: "phx", lat: 33.45, lng: -112.07, city: "phoenix", city_name: "Phoenix", country_code: "US")
    @headers = sign_in(@me)
  end

  def checkin(user, cafe, at)
    travel_to(at) { Checkin.create!(user: user, cafe: cafe, rating: 4, drink: "Latte #{user.username} #{at.to_i}") }
  end

  def feed(params = {}, headers: @headers)
    get "/v1/feed", params: { scope: "for_you", **TJ }.merge(params), headers: headers
    assert_response :ok
    response.parsed_body
  end

  test "une lo mío, amigos, seguidos, reposts y cercanos con su razón, por fecha del evento" do
    own = checkin(@me, @phx, 6.hours.ago)
    friend = checkin(@friend, @phx, 5.hours.ago)
    followed = checkin(@followed, @phx, 4.hours.ago)
    nearby = checkin(@stranger, @tj, 3.hours.ago)
    reposted = checkin(@far, @phx, 10.hours.ago)
    travel_to(1.hour.ago) { Repost.create!(user: @followed, checkin: reposted) }
    checkin(@far, @phx, 2.hours.ago) # lejos y sin relación: no sale

    body = feed
    assert_equal [ reposted.id, nearby.id, followed.id, friend.id, own.id ], body["items"].map { _1["id"] }
    assert_equal %w[repost nearby following friend own], body["items"].map { _1["feed_reason"] }
    assert_equal "followed", body["items"].first["reposted_by"]["username"]
    assert_nil body["items"].second["reposted_by"]
    assert_equal "Tijuana", body["area_name"]
    assert_nil body["next_cursor"]
    assert_equal body["items"].map { _1["feed_id"] }.uniq.size, 5
  end

  test "sin duplicados: un check-in sale una vez con la razón más fuerte" do
    # De un amigo, en un lugar cercano y reposteado por alguien que sigo → friend (fecha del check-in).
    c1 = checkin(@friend, @tj, 5.hours.ago)
    travel_to(1.hour.ago) { Repost.create!(user: @followed, checkin: c1) }
    # De un desconocido cercano, reposteado por dos que sigo → repost, el más reciente.
    c2 = checkin(@stranger, @tj, 6.hours.ago)
    travel_to(3.hours.ago) { Repost.create!(user: @friend, checkin: c2) }
    travel_to(2.hours.ago) { Repost.create!(user: @followed, checkin: c2) }
    # Mío, reposteado por un amigo → own.
    c3 = checkin(@me, @tj, 7.hours.ago)
    travel_to(30.minutes.ago) { Repost.create!(user: @friend, checkin: c3) }

    items = feed["items"]
    assert_equal [ c2.id, c1.id, c3.id ], items.map { _1["id"] }
    assert_equal %w[repost friend own], items.map { _1["feed_reason"] }
    assert_equal "followed", items.first["reposted_by"]["username"]
  end

  test "sin bloqueados ni baneados (autores ni quien repostea)" do
    blocked = checkin(@stranger, @tj, 2.hours.ago)
    Block.create!(blocker: @stranger, blocked: @me) # me bloqueó a mí
    banned_post = checkin(@far, @tj, 1.hour.ago)
    @far.ban!
    reposted = checkin(@friend, @phx, 3.hours.ago)
    other = create_user(email: "o@example.com", username: "other")
    by_other = checkin(other, @phx, 4.hours.ago)
    Repost.create!(user: @followed, checkin: by_other)
    @followed.ban!

    ids = feed["items"].map { _1["id"] }
    assert_not_includes ids, blocked.id
    assert_not_includes ids, banned_post.id
    assert_not_includes ids, by_other.id
    assert_includes ids, reposted.id
  end

  test "cursor opaco de 20 en 20 recorre todo sin repetir ni saltar" do
    45.times { |i| checkin([ @friend, @stranger, @me ][i % 3], @tj, (100 - i).minutes.ago) }
    5.times { |i| Repost.create!(user: @followed, checkin: checkin(@far, @phx, 1.day.ago - i.minutes)) }

    seen = []
    cursor = nil
    pages = 0
    loop do
      body = feed(cursor ? { cursor: cursor } : {})
      pages += 1
      seen.concat(body["items"].map { _1["id"] })
      assert body["next_cursor"].nil? || body["next_cursor"].is_a?(String)
      cursor = body["next_cursor"]
      break unless cursor
    end
    assert_equal 3, pages
    assert_equal 50, seen.size
    assert_equal seen.uniq, seen
  end

  test "cursor inválido = primera página" do
    checkin(@me, @tj, 1.hour.ago)
    assert_equal 1, feed({ cursor: "basura!!" })["items"].size
  end

  test "sin lat/lng usa la ciudad por defecto; sin sesión es solo nearby con la misma forma" do
    near = checkin(@stranger, @tj, 1.hour.ago)
    checkin(@friend, @phx, 2.hours.ago)

    get "/v1/feed", params: { scope: "for_you" }
    body = response.parsed_body
    assert_response :ok
    assert_equal [ near.id ], body["items"].map { _1["id"] }
    assert_equal "nearby", body["items"].first["feed_reason"]
    assert_equal "Tijuana", body["area_name"]
    assert body.key?("next_cursor")
    assert_not body["items"].first.key?("liked")

    get "/v1/feed", params: { scope: "for_you" }, headers: @headers
    assert_equal 2, response.parsed_body["items"].size
    assert_equal false, response.parsed_body["items"].first["liked"]
  end

  test "los scopes viejos siguen igual" do
    checkin(@friend, @tj, 1.hour.ago)
    get "/v1/feed", params: { scope: "friends" }, headers: @headers
    body = response.parsed_body
    assert_equal %w[items next_before], body.keys.sort
    get "/v1/feed", params: { scope: "nearby", **TJ }
    assert_equal %w[area_name items next_before], response.parsed_body.keys.sort
    assert_not response.parsed_body["items"].first.key?("feed_reason")
  end
end
