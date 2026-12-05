require "test_helper"

class ApplicationCable::ConnectionTest < ActionCable::Connection::TestCase
  setup do
    @rafa = create_user
    _session, @token = Session.start!(@rafa)
  end

  test "conecta con ?token=" do
    connect params: { token: @token }
    assert_equal @rafa, connection.current_user
  end

  test "conecta con Authorization: Bearer" do
    connect headers: { "Authorization" => "Bearer #{@token}" }
    assert_equal @rafa, connection.current_user
  end

  test "rechaza sin token, con token inválido o con la cuenta suspendida" do
    assert_reject_connection { connect }
    assert_reject_connection { connect params: { token: "malo" } }
    @rafa.update_columns(banned_at: Time.current)
    assert_reject_connection { connect params: { token: @token } }
  end
end
