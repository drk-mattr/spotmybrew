require "test_helper"

class CafeTest < ActiveSupport::TestCase
  test "el promedio bayesiano no deja que una sola calificación de 5 gane" do
    one_five = Cafe.bayesian_score(sum: 5, count: 1, mean: 4.0)
    many_good = Cafe.bayesian_score(sum: 4.6 * 40, count: 40, mean: 4.0)

    assert_operator many_good, :>, one_five
  end

  test "sin calificaciones no hay score" do
    assert_nil Cafe.bayesian_score(sum: 0, count: 0, mean: 4.0)
  end

  test "from_place! reutiliza la cafetería existente sin llamar a Google" do
    cafe = create_cafe
    assert_equal cafe, Cafe.from_place!("place_tostador")
  end

  test "from_place! crea la cafetería con los detalles de Google" do
    stub_request(:get, "https://places.googleapis.com/v1/places/place_lamesa")
      .to_return(status: 200, body: places_fixture("details"), headers: { "Content-Type" => "application/json" })

    with_env("GOOGLE_PLACES_API_KEY" => "test") do
      cafe = Cafe.from_place!("place_lamesa")
      assert_equal "Café La Mesa", cafe.name
      assert_equal "tijuana", cafe.city
    end
  end

  private
    def with_env(vars)
      old = vars.keys.to_h { [ _1, ENV[_1] ] }
      vars.each { ENV[_1] = _2 }
      yield
    ensure
      old.each { ENV[_1] = _2 }
    end
end
