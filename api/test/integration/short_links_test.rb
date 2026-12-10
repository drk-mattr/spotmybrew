require "test_helper"

class ShortLinksTest < ActionDispatch::IntegrationTest
  IPHONE = "Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 Mobile/15E148 Safari/604.1"
  ANDROID = "Mozilla/5.0 (Linux; Android 15; Pixel 9) AppleWebKit/537.36 Chrome/131.0 Mobile Safari/537.36"
  WHATSAPP = "WhatsApp/2.24.25.78 i"

  setup do
    @old_env = ENV.to_h.slice("SHORT_LINK_SECRET", "SUPERADMIN_EMAILS")
    ENV["SHORT_LINK_SECRET"] = "s3cret"
    ENV["SUPERADMIN_EMAILS"] = "jefe@example.com"
    @rafa = create_user
    @cafe = create_cafe(name: "Praga Café")
    @checkin = Checkin.create!(user: @rafa, cafe: @cafe, rating: 4.5, drink: "Latte")
  end

  teardown { @old_env.each { |k, v| ENV[k] = v } }

  def web_open(code, ua: IPHONE, ip: "1.2.3.4", country: "MX", referrer: nil)
    post "/v1/links/#{code}/open", headers: { "X-Short-Link-Secret" => "s3cret" }, as: :json,
      params: { via: "web", visitor_ip: ip, visitor_ua: ua, visitor_country: country, referrer: referrer }
  end

  test "crear: un código opaco por persona, destino y canal; sin ids en la URL" do
    post "/v1/links", params: { path: "/cafeterias/#{@cafe.slug}", channel: "whatsapp" }, headers: sign_in(@rafa), as: :json
    assert_response :created
    body = response.parsed_body
    assert_match(/\A[1-9A-HJ-NP-Za-km-z]{7}\z/, body["code"])
    assert_equal "https://spotmybrew.com/s/#{body['code']}", body["url"]
    assert_equal "/cafeterias/#{@cafe.slug}", body["path"]

    post "/v1/links", params: { path: "https://spotmybrew.com/cafeterias/#{@cafe.slug}/", channel: "WhatsApp" }, headers: sign_in(@rafa), as: :json
    assert_response :ok
    assert_equal body["code"], response.parsed_body["code"]

    post "/v1/links", params: { path: "/cafeterias/#{@cafe.slug}", channel: "copy" }, headers: sign_in(@rafa), as: :json
    assert_response :created
    assert_not_equal body["code"], response.parsed_body["code"]
    assert_equal @rafa, ShortLink.find_by(code: body["code"]).user
  end

  test "crear sin sesión, para calificación, perfil e invitación" do
    [ "/cafeterias/#{@cafe.slug}?checkin=#{@checkin.public_id}", "/u/rafa", "/i/RAFA" ].each do |path|
      post "/v1/links", params: { path: path }, as: :json
      assert_response :created, path
    end
    assert_equal %w[checkin invite profile], ShortLink.all.map(&:target_kind).sort
    assert_nil ShortLink.first.user
  end

  test "crear: solo destinos que existen dentro de spotmybrew.com" do
    [ "https://evil.com/cafeterias/#{@cafe.slug}", "/cafeterias/no-existe", "/cafeterias/#{@cafe.id}",
      "/cafeterias/#{@cafe.slug}?checkin=AAAAAAAAAA", "/u/nadie", "/entrar", "javascript:alert(1)", "//evil.com/u/rafa" ].each do |path|
      post "/v1/links", params: { path: path }, as: :json
      assert_response :unprocessable_entity, path
    end
    assert_equal 0, ShortLink.count
  end

  test "abrir desde la web cuenta clic, únicos y desglose; no guarda la IP" do
    link = ShortLink.for!(user: @rafa, path: "/cafeterias/#{@cafe.slug}", channel: "whatsapp")
    web_open(link.code)
    assert_response :ok
    assert_equal "/cafeterias/#{@cafe.slug}", response.parsed_body["path"]
    web_open(link.code) # mismo visitante: clic pero no único
    web_open(link.code, ua: ANDROID, ip: "5.6.7.8", country: "US", referrer: "https://www.instagram.com/p/x")

    stat = link.daily_stats.sole
    assert_equal [ 3, 2, 0, 0 ], [ stat.clicks, stat.uniques, stat.app_opens, stat.previews ]
    assert_equal 3, link.reload.clicks_count
    counts = link.daily_counts.pluck(:dimension, :value, :clicks).sort
    assert_includes counts, [ "platform", "ios", 2 ]
    assert_includes counts, [ "platform", "android", 1 ]
    assert_includes counts, [ "country", "MX", 2 ]
    assert_includes counts, [ "referrer", "direct", 2 ]
    assert_includes counts, [ "referrer", "instagram.com", 1 ]
    assert_includes counts, [ "via", "web", 3 ]

    dump = [ ShortLinkVisitor.all, ShortLinkDailyCount.all, ShortLinkDailyStat.all, ShortLink.all ].flat_map { _1.map(&:attributes) }.to_s
    assert_not_includes dump, "1.2.3.4"
    assert_not_includes dump, "5.6.7.8"
  end

  test "las vistas previas de WhatsApp y robots no cuentan como clic" do
    link = ShortLink.for!(user: nil, path: "/u/rafa")
    web_open(link.code, ua: WHATSAPP)
    web_open(link.code, ua: "facebookexternalhit/1.1")
    assert_response :ok
    stat = link.daily_stats.sole
    assert_equal [ 0, 2 ], [ stat.clicks, stat.previews ]
    assert_equal 0, link.reload.clicks_count
  end

  test "abrir desde la app cuenta como app_open con su plataforma" do
    link = ShortLink.for!(user: nil, path: "/u/rafa")
    post "/v1/links/#{link.code}/open", params: { via: "app", platform: "android" }, headers: { "User-Agent" => "okhttp/4.12" }, as: :json
    assert_response :ok
    assert_equal "/u/rafa", response.parsed_body["path"]
    stat = link.daily_stats.sole
    assert_equal [ 1, 1, 1 ], [ stat.clicks, stat.uniques, stat.app_opens ]
    assert_includes link.daily_counts.pluck(:dimension, :value), [ "platform", "android" ]
    assert_includes link.daily_counts.pluck(:dimension, :value), [ "via", "app" ]
  end

  test "sin el secreto, los datos del visitante que mande el cliente se ignoran" do
    link = ShortLink.for!(user: nil, path: "/u/rafa")
    post "/v1/links/#{link.code}/open", params: { via: "web", visitor_ua: IPHONE, visitor_country: "FR", referrer: "https://x.com" },
      headers: { "User-Agent" => ANDROID }, as: :json
    values = link.daily_counts.pluck(:dimension, :value)
    assert_includes values, [ "platform", "android" ]
    assert_not_includes values, [ "country", "FR" ]
    assert_includes values, [ "referrer", "direct" ]
  end

  test "código que no existe → 404" do
    post "/v1/links/zzzzzzz/open", as: :json
    assert_response :not_found
  end

  test "los visitantes de días anteriores se borran" do
    link = ShortLink.for!(user: nil, path: "/u/rafa")
    ShortLinkVisitor.create!(short_link: link, day: 2.days.ago.to_date, digest: "a")
    ShortLinkVisitor.create!(short_link: link, day: Time.current.to_date, digest: "b")
    ShortLinkVisitor.purge_old!
    assert_equal %w[b], ShortLinkVisitor.pluck(:digest)
  end

  test "superadmin ve totales, serie, desglose y top; los demás 404" do
    boss = create_user(email: "jefe@example.com", username: "jefe")
    link = ShortLink.for!(user: @rafa, path: "/cafeterias/#{@cafe.slug}", channel: "whatsapp")
    web_open(link.code)
    web_open(link.code, ua: WHATSAPP)
    post "/v1/links/#{link.code}/open", params: { via: "app", platform: "ios" }, as: :json

    [ {}, sign_in(@rafa) ].each do |headers|
      get "/v1/superadmin/links", headers: headers
      assert_response :not_found
    end

    get "/v1/superadmin/links?days=7", headers: sign_in(boss)
    assert_response :ok
    body = response.parsed_body
    assert_equal 7, body["series"].size
    assert_equal({ "clicks" => 2, "uniques" => 2, "app_opens" => 1, "previews" => 1 }, body["totals"].slice("clicks", "uniques", "app_opens", "previews"))
    assert_equal 2, body["series"].last["clicks"]
    assert_equal [ { "value" => "whatsapp", "clicks" => 2 } ], body["breakdown"]["channel"]
    assert_equal [ { "value" => "place", "clicks" => 2 } ], body["breakdown"]["kind"]
    assert_equal [ { "value" => "ios", "clicks" => 2 } ], body["breakdown"]["platform"]
    top = body["links"].sole
    assert_equal [ link.code, 2, "rafa" ], [ top["code"], top["clicks"], top["user"]["username"] ]

    get "/v1/superadmin/links/#{link.code}", headers: sign_in(boss)
    assert_response :ok
    assert_equal 2, response.parsed_body["totals"]["clicks"]
    assert_equal "/cafeterias/#{@cafe.slug}", response.parsed_body["link"]["path"]
  end
end
