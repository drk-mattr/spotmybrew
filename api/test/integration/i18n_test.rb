require "test_helper"

class I18nTest < ActionDispatch::IntegrationTest
  setup do
    @rafa = create_user
    @headers = sign_in(@rafa)
  end

  test "GET /v1/locales es público y sale de la lista única" do
    get "/v1/locales"
    assert_response :ok
    assert_equal({ "items" => [ { "code" => "es", "name" => "Español" }, { "code" => "en", "name" => "English" } ], "default" => "es" },
      response.parsed_body)
    assert_equal Spotmybrew::SUPPORTED_LOCALES, I18n.available_locales.map(&:to_s)
  end

  test "sin sesión: Accept-Language decide el idioma; si no se soporta, español" do
    get "/v1/me"
    assert_equal "No autorizado", response.parsed_body["error"]

    get "/v1/me", headers: { "Accept-Language" => "en-US,en;q=0.9,es;q=0.8" }
    assert_equal "Unauthorized", response.parsed_body["error"]

    get "/v1/me", headers: { "Accept-Language" => "fr-FR,fr;q=0.9" }
    assert_equal "No autorizado", response.parsed_body["error"]

    get "/v1/me", headers: { "Accept-Language" => "fr;q=1, en;q=0.5" }
    assert_equal "Unauthorized", response.parsed_body["error"]

    get "/v1/cafes/0", headers: { "Accept-Language" => "en" }
    assert_equal "Not found", response.parsed_body["error"]
  end

  test "con sesión gana el idioma del usuario sobre Accept-Language" do
    @rafa.update!(locale: "en")
    patch "/v1/me", params: { username: "X" }, headers: @headers.merge("Accept-Language" => "es"), as: :json
    assert_response :unprocessable_entity
    assert_equal "Username must be 3 to 20 letters, numbers or _", response.parsed_body["error"]

    @rafa.update!(locale: "es")
    patch "/v1/me", params: { username: "X" }, headers: @headers.merge("Accept-Language" => "en"), as: :json
    assert_equal "Usuario debe tener de 3 a 20 letras, números o _", response.parsed_body["error"]

    @rafa.update!(locale: nil)
    patch "/v1/me", params: { username: "X" }, headers: @headers.merge("Accept-Language" => "en"), as: :json
    assert_equal "Username must be 3 to 20 letters, numbers or _", response.parsed_body["error"]
  end

  test "los mensajes estándar de Rails también salen en español" do
    cafe = create_cafe
    post "/v1/checkins", params: { cafe_id: cafe.id, rating: 4, note: "x" * 501 }, headers: @headers, as: :json
    assert_response :unprocessable_entity
    assert_equal "Nota es demasiado largo (máximo 500 caracteres)", response.parsed_body["error"]
  end

  test "settings: GET con defaults y PATCH parcial" do
    get "/v1/me/settings"
    assert_response :unauthorized

    get "/v1/me/settings", headers: @headers
    assert_response :ok
    assert_equal({ "locale" => "es", "comments_enabled" => true,
      "push" => { "follow" => true, "follow_request" => true, "like" => true, "comment" => true, "repost" => true, "friend_post" => true, "claim" => true, "message" => true, "invite_joined" => true, "nearby" => false, "mention" => true } },
      response.parsed_body)

    patch "/v1/me/settings", params: { push: { like: false, unknown: false } }, headers: @headers, as: :json
    assert_response :ok
    assert_equal false, response.parsed_body["push"]["like"]
    assert_equal true, response.parsed_body["push"]["follow"]
    assert_equal true, response.parsed_body["comments_enabled"], "vienen prendidos"

    patch "/v1/me/settings", params: { locale: "en-US", comments_enabled: false }, headers: @headers, as: :json
    assert_response :ok
    assert_equal "en", response.parsed_body["locale"]
    assert_equal false, response.parsed_body["comments_enabled"]
    assert_equal false, response.parsed_body["push"]["like"], "lo que no mandas no cambia"
    @rafa.reload
    assert_equal "en", @rafa.locale
    assert_not @rafa.push_enabled?(:like)
    assert @rafa.push_enabled?(:comment)

    get "/v1/me", headers: @headers
    body = response.parsed_body
    assert_equal "en", body["locale"]
    assert_equal false, body["comments_enabled"]
    assert_equal false, body["superadmin"]
  end

  test "settings: valores inválidos → 422 en el idioma del usuario" do
    patch "/v1/me/settings", params: { locale: "fr" }, headers: @headers, as: :json
    assert_response :unprocessable_entity
    assert_equal "Idioma no disponible", response.parsed_body["error"]

    @rafa.update!(locale: "en")
    patch "/v1/me/settings", params: { comments_enabled: "maybe" }, headers: @headers, as: :json
    assert_response :unprocessable_entity
    assert_equal "comments_enabled must be true or false", response.parsed_body["error"]
    assert @rafa.reload.comments_enabled, "un valor inválido no cambia nada"
  end

  test "el correo del código sale en el idioma del request" do
    I18n.with_locale(:en) do
      mail = LoginCodeMailer.code("ana@example.com", "042719")
      assert_equal "042719 is your SpotMyBrew code", mail.subject
      assert_includes mail.html_part.body.to_s, "You&#39;re almost in."
      assert_includes mail.html_part.body.to_s, '<html lang="en">'
      assert_includes mail.text_part.body.to_s, "Your sign-in code is:"
    end

    assert_enqueued_with(job: ActionMailer::MailDeliveryJob) do
      post "/v1/auth/code", params: { email: "ana@example.com" }, headers: { "Accept-Language" => "en" }, as: :json
    end
    job = ActiveJob::Base.queue_adapter.enqueued_jobs.last
    assert_equal "en", job["locale"]
  end

  # Mensajes estándar de Rails: en inglés ya vienen con Rails; en los demás idiomas van en su yml.
  RAILS_MESSAGES = /\A(accepted|blank|confirmation|empty|equal_to|even|exclusion|greater_than|greater_than_or_equal_to|in|inclusion|invalid|less_than|less_than_or_equal_to|not_a_number|not_an_integer|odd|other_than|present|required|taken|too_long|too_short|wrong_length)(\.|\z)/

  test "cada yml trae las mismas llaves propias que es.yml" do
    flat = ->(hash, prefix = nil) {
      hash.flat_map { |k, v| key = [ prefix, k ].compact.join("."); v.is_a?(Hash) ? flat.(v, key) : [ key ] }
    }
    es = YAML.load_file(Rails.root.join("config/locales/es.yml"))["es"]
    Spotmybrew::SUPPORTED_LOCALES.each do |code|
      data = YAML.load_file(Rails.root.join("config/locales/#{code}.yml"))[code]
      assert data["locale_name"].present?, code
      %w[api push chat login_code_mailer].each { assert_equal flat.(es[_1]).sort, flat.(data[_1]).sort, "#{code}.#{_1}" }
      assert_equal flat.(es["errors"]["messages"]).grep_v(RAILS_MESSAGES).sort,
        flat.(data["errors"]["messages"]).grep_v(RAILS_MESSAGES).sort, "#{code}.errors.messages"
    end
  end
end
