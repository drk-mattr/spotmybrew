require "test_helper"

class PushTest < ActionDispatch::IntegrationTest
  include ActiveJob::TestHelper

  APNS_SANDBOX = "https://api.sandbox.push.apple.com/3/device".freeze
  APNS_PRODUCTION = "https://api.push.apple.com/3/device".freeze
  FCM_SEND = "https://fcm.googleapis.com/v1/projects/smb-test/messages:send".freeze
  OAUTH = "https://oauth2.googleapis.com/token".freeze

  setup do
    @rafa = create_user
    @ana = create_user(email: "ana@example.com", username: "ana")
    @headers = sign_in(@rafa)
    @cafe = create_cafe(name: "Café X")
    Push::Apns.reset!
    Push::Fcm.reset!
    Push.warned.clear
    @env = {
      "APNS_KEY" => OpenSSL::PKey::EC.generate("prime256v1").to_pem,
      "APNS_KEY_ID" => "KEY123", "APNS_TEAM_ID" => "N7C26WC5U7", "APNS_TOPIC" => "com.spotmybrew.app",
      "FCM_PROJECT_ID" => "smb-test",
      "FCM_SERVICE_ACCOUNT_JSON" => { client_email: "push@smb-test.iam.gserviceaccount.com",
        private_key: OpenSSL::PKey::RSA.generate(2048).to_pem, token_uri: OAUTH }.to_json
    }
  end

  def with_env(vars)
    old = vars.keys.to_h { [ _1, ENV[_1] ] }
    vars.each { |k, v| ENV[k] = v }
    yield
  ensure
    old.each { |k, v| ENV[k] = v }
  end

  # Dispositivos

  test "registrar dispositivo pide sesión, hace upsert por token y lo reasigna" do
    post "/v1/devices", params: { token: "abc", platform: "ios" }, as: :json
    assert_response :unauthorized

    post "/v1/devices", params: { token: "abc", platform: "ios", environment: "sandbox", app_version: "1.3.0", locale: "en-US" },
      headers: @headers, as: :json
    assert_response :created
    device = Device.sole
    assert_equal [ @rafa.id, "ios", "sandbox", "1.3.0", "en" ], [ device.user_id, device.platform, device.environment, device.app_version, device.locale ]
    assert_not response.parsed_body.key?("token")

    post "/v1/devices", params: { token: "abc", platform: "ios" }, headers: sign_in(@ana), as: :json
    assert_response :created
    assert_equal @ana.id, Device.sole.user_id
    assert_equal "production", Device.sole.environment

    post "/v1/devices", params: { token: "fcm:tok-1_x", platform: "android", environment: "sandbox" }, headers: @headers, as: :json
    assert_nil Device.find_by(token: "fcm:tok-1_x").environment
  end

  test "valida platform y environment" do
    post "/v1/devices", params: { token: "abc", platform: "web" }, headers: @headers, as: :json
    assert_response :unprocessable_entity
    assert_equal "platform debe ser ios o android", response.parsed_body["error"]
    post "/v1/devices", params: { token: "abc", platform: "ios", environment: "dev" }, headers: @headers, as: :json
    assert_response :unprocessable_entity
    post "/v1/devices", params: { platform: "ios" }, headers: @headers, as: :json
    assert_response :bad_request
  end

  test "DELETE /v1/devices/:token borra solo el mío; borrar cuenta o banear borra sus devices" do
    Device.create!(user: @rafa, token: "fcm:tok-1_x", platform: "android")
    Device.create!(user: @ana, token: "de-ana", platform: "ios")

    delete "/v1/devices/de-ana", headers: @headers
    assert_response :no_content
    assert Device.exists?(token: "de-ana")
    delete "/v1/devices/fcm:tok-1_x", headers: @headers
    assert_response :no_content
    assert_not Device.exists?(token: "fcm:tok-1_x")

    @ana.ban!
    assert_equal 0, Device.count
    Device.create!(user: @rafa, token: "x", platform: "ios")
    @rafa.destroy_account!
    assert_equal 0, Device.count
  end

  # Encolar

  test "un aviso nuevo encola push solo si hay devices y el kind está prendido" do
    assert_no_enqueued_jobs(only: PushJob) { Follow.create!(follower: @ana, followed: @rafa) }

    Device.create!(user: @rafa, token: "t1", platform: "ios")
    Follow.delete_all
    Notification.delete_all
    assert_enqueued_jobs(1, only: PushJob) { Follow.create!(follower: @ana, followed: @rafa) }

    @rafa.update!(push_settings: { "like" => false })
    checkin = Checkin.create!(user: @rafa, cafe: @cafe, rating: 4)
    assert_no_enqueued_jobs(only: PushJob) { Like.create!(user: @ana, checkin: checkin) }
  end

  test "dedupe: el mismo like no vuelve a mandar push" do
    Device.create!(user: @rafa, token: "t1", platform: "ios")
    checkin = Checkin.create!(user: @rafa, cafe: @cafe, rating: 4)
    assert_enqueued_jobs(1, only: PushJob) do
      post "/v1/checkins/#{checkin.id}/like", headers: sign_in(@ana)
      delete "/v1/checkins/#{checkin.id}/like", headers: sign_in(@ana)
      post "/v1/checkins/#{checkin.id}/like", headers: sign_in(@ana)
    end
  end

  # Enviar

  test "APNs: manda con JWT al host del environment, en el idioma del destinatario, con badge y target" do
    @rafa.update!(locale: "en")
    Device.create!(user: @rafa, token: "iostoken", platform: "ios", environment: "sandbox")
    checkin = Checkin.create!(user: @rafa, cafe: @cafe, rating: 4, drink: "Latte")
    like = Like.create!(user: @ana, checkin: checkin)
    notification = Notification.last
    req = nil
    stub_request(:post, "#{APNS_SANDBOX}/iostoken").with { req = _1 }.to_return(status: 200)

    with_env(@env) { PushJob.perform_now(notification.id) }

    assert req, "no se mandó el push"
    begin
      payload = JSON.parse(req.body)
      assert_equal "@ana liked your Latte rating at Café X", payload.dig("aps", "alert", "body")
      assert_equal "SpotMyBrew", payload.dig("aps", "alert", "title")
      assert_equal 1, payload.dig("aps", "badge")
      assert_equal({ "type" => "checkin", "id" => checkin.id }, payload["target"])
      assert_equal notification.id, payload["notification_id"]
      assert_equal "like", payload["kind"]
      assert_equal "com.spotmybrew.app", req.headers["Apns-Topic"]
      header, = req.headers["Authorization"].delete_prefix("bearer ").split(".")
      assert_equal({ "alg" => "ES256", "typ" => "JWT", "kid" => "KEY123" }, JSON.parse(Base64.urlsafe_decode64(header)))
    end
    assert_equal "sent", PushDelivery.sole.status
    assert_equal [ notification.id, @rafa.id, "ios" ], [ PushDelivery.sole.notification_id, PushDelivery.sole.user_id, PushDelivery.sole.platform ]
    assert like
  end

  test "APNs: token inválido (410 / BadDeviceToken) borra el device" do
    Device.create!(user: @rafa, token: "gone", platform: "ios")
    Device.create!(user: @rafa, token: "bad", platform: "ios", environment: "sandbox")
    stub_request(:post, "#{APNS_PRODUCTION}/gone").to_return(status: 410, body: { reason: "Unregistered" }.to_json)
    stub_request(:post, "#{APNS_SANDBOX}/bad").to_return(status: 400, body: { reason: "BadDeviceToken" }.to_json)
    Follow.create!(follower: @ana, followed: @rafa)

    with_env(@env) { PushJob.perform_now(Notification.last.id) }
    assert_equal 0, Device.count
    assert_equal %w[failed failed], PushDelivery.pluck(:status)
    assert PushDelivery.pluck(:error).all? { _1.start_with?("invalid_token") }
  end

  test "APNs: otros errores o la red caída no borran el device ni truenan" do
    Device.create!(user: @rafa, token: "t1", platform: "ios")
    Device.create!(user: @rafa, token: "t2", platform: "ios")
    stub_request(:post, "#{APNS_PRODUCTION}/t1").to_return(status: 500, body: { reason: "InternalServerError" }.to_json)
    stub_request(:post, "#{APNS_PRODUCTION}/t2").to_timeout
    Follow.create!(follower: @ana, followed: @rafa)

    with_env(@env) { PushJob.perform_now(Notification.last.id) }
    assert_equal 2, Device.count
    assert_equal %w[failed failed], PushDelivery.pluck(:status)
    assert_equal "500 InternalServerError", PushDelivery.order(:id).first.error
  end

  test "FCM: pide access token, manda data como strings y UNREGISTERED borra el device" do
    Device.create!(user: @rafa, token: "android-ok", platform: "android")
    Device.create!(user: @rafa, token: "android-gone", platform: "android")
    oauth = stub_request(:post, OAUTH).to_return(status: 200, headers: { "content-type" => "application/json" },
      body: { access_token: "ya29.token", expires_in: 3599 }.to_json)
    req = nil
    stub_request(:post, FCM_SEND).with { JSON.parse(_1.body).dig("message", "token") == "android-ok" && (req = _1) }
      .to_return(status: 200, body: { name: "projects/smb-test/messages/1" }.to_json)
    stub_request(:post, FCM_SEND).with { JSON.parse(_1.body).dig("message", "token") == "android-gone" }
      .to_return(status: 404, body: { error: { code: 404, status: "NOT_FOUND", message: "Requested entity was not found.",
        details: [ { "@type" => "type.googleapis.com/google.firebase.fcm.v1.FcmError", "errorCode" => "UNREGISTERED" } ] } }.to_json)
    Follow.create!(follower: @ana, followed: @rafa)
    notification = Notification.last

    with_env(@env) { PushJob.perform_now(notification.id) }

    assert_requested(oauth, times: 1)
    assert req, "no se mandó el push"
    begin
      message = JSON.parse(req.body)["message"]
      assert_equal "Bearer ya29.token", req.headers["Authorization"]
      assert_equal "@ana te empezó a seguir", message.dig("notification", "body")
      assert_equal({ "notification_id" => notification.id.to_s, "kind" => "follow", "target_type" => "user",
        "target_id" => @ana.id.to_s, "target_username" => "ana",
        "target" => { type: "user", id: @ana.id, username: "ana" }.to_json }, message["data"])
    end
    assert_equal [ "android-ok" ], Device.pluck(:token)
    assert_equal %w[failed sent], PushDelivery.order(:status).pluck(:status)
  end

  test "FCM: INVALID_ARGUMENT de payload no borra el device; el de token sí" do
    Device.create!(user: @rafa, token: "a1", platform: "android")
    stub_request(:post, OAUTH).to_return(status: 200, body: { access_token: "t", expires_in: 3600 }.to_json)
    stub_request(:post, FCM_SEND).to_return(
      { status: 400, body: { error: { status: "INVALID_ARGUMENT", message: "Invalid JSON payload received." } }.to_json },
      { status: 400, body: { error: { status: "INVALID_ARGUMENT", message: "The registration token is not a valid FCM registration token" } }.to_json }
    )
    Follow.create!(follower: @ana, followed: @rafa)
    with_env(@env) do
      PushJob.perform_now(Notification.last.id)
      assert Device.exists?(token: "a1")
      PushJob.perform_now(Notification.last.id)
      assert_not Device.exists?(token: "a1")
    end
  end

  test "sin ENV de la plataforma: skipped, un solo aviso en el log y nada truena" do
    Device.create!(user: @rafa, token: "t1", platform: "ios")
    Device.create!(user: @rafa, token: "t2", platform: "android")
    Follow.create!(follower: @ana, followed: @rafa)
    logs = StringIO.new
    old_logger = Rails.logger
    Rails.logger = ActiveSupport::Logger.new(logs)
    blank = @env.transform_values { nil }
    with_env(blank) do
      2.times { PushJob.perform_now(Notification.last.id) }
    end
    assert_equal 4, PushDelivery.where(status: "skipped").count
    assert_equal 1, logs.string.scan("[push] ios").size
    assert_equal 1, logs.string.scan("[push] android").size
    assert_equal 2, Device.count
  ensure
    Rails.logger = old_logger
  end

  test "push con copy de cada kind" do
    checkin = Checkin.create!(user: @rafa, cafe: @cafe, rating: 4.5, drink: "Latte")
    @rafa.update!(comments_enabled: true)
    comment = Comment.create!(checkin: checkin, user: @ana, body: "Este latte está buenísimo, de verdad, el mejor que he probado en toda la ciudad")
    Repost.create!(user: @ana, checkin: checkin)
    friend_post = Notification.create!(recipient: @rafa, actor: @ana, kind: "friend_post",
      subject: Checkin.create!(user: @ana, cafe: @cafe, rating: 4.5, drink: "Moka"))
    claim = @cafe.claims.create!(user: @rafa, role: "dueño")
    claim.approve!(@ana)

    bodies = Notification.where(recipient: @rafa).order(:id).map { NotificationCopy.body(_1) }
    assert_equal [
      "@ana comentó tu calificación en Café X: “Este latte está buenísimo, de verdad, el mejor que he proba…”",
      "@ana reposteó tu calificación en Café X",
      "@ana calificó Moka en Café X ★ 4.5",
      "Ya eres dueño de Café X en SpotMyBrew"
    ], bodies
    assert_equal({ type: "checkin", id: checkin.id, comment_id: comment.id }, NotificationCopy.target(Notification.find_by(kind: "comment")))
    assert_equal({ type: "cafe", id: @cafe.id }, NotificationCopy.target(Notification.find_by(kind: "claim")))
    assert friend_post
  end

  # friend_post

  test "friend_post: avisa solo a amigos (follow mutuo), uno por check-in" do
    luis = create_user(email: "luis@example.com", username: "luis")
    Follow.create!(follower: @rafa, followed: @ana)
    Follow.create!(follower: @ana, followed: @rafa)
    Follow.create!(follower: luis, followed: @ana) # solo la sigue
    Notification.delete_all

    checkin = nil
    assert_enqueued_with(job: FriendPostJob) { checkin = Checkin.create!(user: @ana, cafe: @cafe, rating: 4, drink: "Latte") }
    2.times { FriendPostJob.perform_now(checkin.id) }

    assert_equal [ @rafa.id ], Notification.where(kind: "friend_post").pluck(:recipient_id)
    assert_equal checkin, Notification.find_by(kind: "friend_post").subject

    get "/v1/notifications", headers: @headers
    item = response.parsed_body["items"].first
    assert_equal "friend_post", item["kind"]
    assert_equal checkin.id, item["subject"]["id"]
  end
end
