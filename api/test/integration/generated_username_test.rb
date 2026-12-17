require "test_helper"

class GeneratedUsernameTest < ActionDispatch::IntegrationTest
  test "al verificar el código la cuenta nace con @usuario automático y se sigue pidiendo elegirlo" do
    _record, code = LoginCode.issue!("nuevo@example.com")
    post "/v1/auth/verify", params: { email: "nuevo@example.com", code: code }, as: :json
    assert_response :created
    body = response.parsed_body
    auto = body["user"]["username"]
    assert_match User::USERNAME_FORMAT, auto
    assert body["user"]["needs_username"]

    # Quedarse con el sugerido también cuenta como elegirlo.
    patch "/v1/me", params: { username: auto }, headers: { "Authorization" => "Bearer #{body['token']}" }, as: :json
    assert_response :ok
    assert_equal auto, response.parsed_body["username"]
    assert_not response.parsed_body["needs_username"]
    assert_not User.find_by!(email: "nuevo@example.com").username_generated?
  end

  test "las cuentas con @usuario automático no salen en sugerencias" do
    user = User.create!(email: "nuevo@example.com")
    assert user.username_generated?
    assert_not Suggestions.new(create_user, limit: 10).send(:eligible).exists?(id: user.id)
  end
end
