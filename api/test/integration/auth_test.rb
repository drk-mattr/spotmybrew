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

class ReviewLoginTest < ActionDispatch::IntegrationTest
  include ActionMailer::TestHelper

  setup do
    @old = ENV.values_at("REVIEW_LOGIN_EMAIL", "REVIEW_LOGIN_CODE")
    ENV["REVIEW_LOGIN_EMAIL"] = "Revision@Example.com"
    ENV["REVIEW_LOGIN_CODE"] = "246810"
  end

  teardown do
    ENV["REVIEW_LOGIN_EMAIL"], ENV["REVIEW_LOGIN_CODE"] = @old
  end

  test "la cuenta de revisión no recibe correo y entra con el código fijo" do
    assert_no_enqueued_emails do
      post "/v1/auth/code", params: { email: "revision@example.com" }, as: :json
    end
    assert_response :accepted
    assert_equal 0, LoginCode.count

    post "/v1/auth/verify", params: { email: "revision@example.com", code: "000000" }, as: :json
    assert_response :unauthorized

    post "/v1/auth/verify", params: { email: " REVISION@example.com ", code: "246810" }, as: :json
    assert_response :created
    assert response.parsed_body["token"].present?
    assert_equal "revision@example.com", response.parsed_body.dig("user", "email")
  end

  test "el código fijo no sirve para otros emails" do
    assert_enqueued_emails 1 do
      post "/v1/auth/code", params: { email: "rafa@example.com" }, as: :json
    end
    post "/v1/auth/verify", params: { email: "rafa@example.com", code: "246810" }, as: :json
    assert_response :unauthorized
  end

  test "sin las variables (o con un código que no es de 6 dígitos) no cambia nada" do
    ENV["REVIEW_LOGIN_CODE"] = nil
    assert_enqueued_emails 1 do
      post "/v1/auth/code", params: { email: "revision@example.com" }, as: :json
    end
    post "/v1/auth/verify", params: { email: "revision@example.com", code: "246810" }, as: :json
    assert_response :unauthorized

    ENV["REVIEW_LOGIN_CODE"] = "1234"
    post "/v1/auth/verify", params: { email: "revision@example.com", code: "1234" }, as: :json
    assert_response :unauthorized
  end

  test "sigue con límite de intentos" do
    11.times { post "/v1/auth/verify", params: { email: "revision@example.com", code: "111111" }, as: :json }
    assert_response :too_many_requests
    post "/v1/auth/verify", params: { email: "revision@example.com", code: "246810" }, as: :json
    assert_response :too_many_requests
  end
end
