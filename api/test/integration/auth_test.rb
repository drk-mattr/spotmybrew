require "test_helper"

class AuthTest < ActionDispatch::IntegrationTest
  include ActionMailer::TestHelper

  test "flujo completo: pedir código, verificar y usar el token" do
    assert_enqueued_emails 1 do
      post "/v1/auth/code", params: { email: "rafa@example.com" }, as: :json
    end
    assert_response :accepted

    code = LoginCode.last
    # El código en claro solo viaja por correo; para la prueba generamos uno nuevo conocido.
    _record, plain = LoginCode.issue!("rafa@example.com")

    post "/v1/auth/verify", params: { email: "rafa@example.com", code: plain }, as: :json
    assert_response :created
    body = response.parsed_body
    assert body["token"].present?
    assert body["user"]["needs_username"]
    assert code.present?

    get "/v1/me", headers: { "Authorization" => "Bearer #{body["token"]}" }
    assert_response :ok
    assert_equal "rafa@example.com", response.parsed_body["email"]
  end

  test "código incorrecto regresa 401" do
    LoginCode.issue!("rafa@example.com")
    post "/v1/auth/verify", params: { email: "rafa@example.com", code: "999999x" }, as: :json
    assert_response :unauthorized
  end

  test "sin token regresa 401" do
    get "/v1/me"
    assert_response :unauthorized
  end

  test "elegir username" do
    user = User.create!(email: "nuevo@example.com")
    patch "/v1/me", params: { username: "@Nuevo_1" }, headers: sign_in(user), as: :json
    assert_response :ok
    assert_equal "nuevo_1", response.parsed_body["username"]

    patch "/v1/me", params: { username: "no válido!" }, headers: sign_in(user), as: :json
    assert_response :unprocessable_entity
  end
end
