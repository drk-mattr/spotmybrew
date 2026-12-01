require "test_helper"

class LoginCodeTest < ActiveSupport::TestCase
  test "el código sirve una sola vez" do
    _record, code = LoginCode.issue!("rafa@example.com")
    assert LoginCode.redeem("rafa@example.com", code)
    refute LoginCode.redeem("rafa@example.com", code)
  end

  test "el código vence a los 10 minutos" do
    _record, code = LoginCode.issue!("rafa@example.com")
    travel 11.minutes do
      refute LoginCode.redeem("rafa@example.com", code)
    end
  end

  test "se bloquea después de 5 intentos" do
    _record, code = LoginCode.issue!("rafa@example.com")
    5.times { refute LoginCode.redeem("rafa@example.com", "000000") unless code == "000000" }
    refute LoginCode.redeem("rafa@example.com", code)
  end

  test "ignora mayúsculas y espacios en el email" do
    _record, code = LoginCode.issue!("Rafa@Example.com ")
    assert LoginCode.redeem("rafa@example.com", code)
  end
end
