require "test_helper"

class InvitesTest < ActionDispatch::IntegrationTest
  include ActiveJob::TestHelper

  setup do
    @ana = create_user(email: "ana@example.com", username: "ana")
  end

  def verify(email, ref: nil)
    _record, code = LoginCode.issue!(email)
    post "/v1/auth/verify", params: { email: email, code: code, ref: ref }.compact, as: :json
    assert_response :created
    response.parsed_body
  end

  test "ref al crear la cuenta: guarda quién invitó; al elegir username lo sigue y le avisa (con push)" do
    Device.create!(user: @ana, token: "tok-ana", platform: "ios")
    body = verify("beto@example.com", ref: " @Ana ")
    beto = User.find_by!(email: "beto@example.com")
    assert_equal @ana.id, beto.invited_by_id
    assert_nil body["user"]["invite_url"], "sin username no hay link"
    assert_equal 0, body["user"]["invited_count"]
    assert_not beto.following?(@ana), "todavía sin username"

    assert_enqueued_with(job: PushJob) do
      patch "/v1/me", params: { username: "beto" }, headers: { "Authorization" => "Bearer #{body['token']}" }, as: :json
    end
    assert_response :ok
    assert beto.reload.following?(@ana)
    assert_equal [ "invite_joined" ], Notification.where(recipient: @ana).pluck(:kind), "solo invite_joined, no follow"
    assert_equal "@beto se unió a SpotMyBrew con tu invitación", NotificationCopy.body(Notification.last)
    assert_equal "@beto joined SpotMyBrew with your invite", I18n.with_locale(:en) { NotificationCopy.body(Notification.last) }
    assert_equal({ type: "user", id: beto.id, username: "beto" }, NotificationCopy.target(Notification.last))

    patch "/v1/me", params: { username: "beto2" }, headers: { "Authorization" => "Bearer #{body['token']}" }, as: :json
    assert_equal 1, Notification.where(recipient: @ana).count, "cambiar el username no vuelve a avisar"

    get "/v1/me", headers: sign_in(@ana)
    me = response.parsed_body
    assert_equal "https://spotmybrew.com/i/ana", me["invite_url"]
    assert_equal 1, me["invited_count"]

    get "/v1/notifications", headers: sign_in(@ana)
    assert_equal "invite_joined", response.parsed_body["items"].first["kind"]
  end

  test "ref solo cuenta cuando la cuenta se crea" do
    beto = create_user(email: "beto@example.com", username: "beto")
    verify("beto@example.com", ref: "ana")
    assert_nil beto.reload.invited_by_id
  end

  test "ref inválido, suspendido o sin username se ignora sin error" do
    verify("uno@example.com", ref: "nadie")
    assert_nil User.find_by!(email: "uno@example.com").invited_by_id

    @ana.ban!
    verify("dos@example.com", ref: "ana")
    assert_nil User.find_by!(email: "dos@example.com").invited_by_id
  end

  test "si se bloquearon antes de elegir username no lo sigue ni avisa" do
    body = verify("beto@example.com", ref: "ana")
    beto = User.find_by!(email: "beto@example.com")
    Block.create!(blocker: @ana, blocked: beto)
    patch "/v1/me", params: { username: "beto" }, headers: { "Authorization" => "Bearer #{body['token']}" }, as: :json
    assert_response :ok
    assert_not beto.following?(@ana)
    assert_equal 0, Notification.where(kind: "invite_joined").count
  end

  test "push invite_joined se puede apagar y viene prendido" do
    headers = sign_in(@ana)
    get "/v1/me/settings", headers: headers
    assert_equal true, response.parsed_body["push"]["invite_joined"]
    patch "/v1/me/settings", params: { push: { invite_joined: false } }, headers: headers, as: :json
    assert_equal false, response.parsed_body["push"]["invite_joined"]
    assert_not @ana.reload.push_enabled?(:invite_joined)
  end
end
