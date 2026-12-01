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
      assert_equal "coffee", cafe.kind
    end
  end

  test "from_place! guarda el kind según los tipos de Google" do
    stub_request(:get, "https://places.googleapis.com/v1/places/place_norte_tap")
      .to_return(status: 200, body: places_fixture("details_beer"), headers: { "Content-Type" => "application/json" })

    with_env("GOOGLE_PLACES_API_KEY" => "test") do
      assert_equal "beer", Cafe.from_place!("place_norte_tap").kind
    end
  end

  test "kind solo acepta coffee o beer y por defecto es coffee" do
    assert_equal "coffee", create_cafe.kind
    cafe = Cafe.new(name: "X", lat: 32.5, lng: -117, city: "tijuana", kind: "wine")
    assert_not cafe.valid?
    assert cafe.errors.key?(:kind)
  end

  test "mapeo de tipos de Google a kind" do
    assert_equal "coffee", PlacesClient.kind_for("coffee_shop")
    assert_equal "coffee", PlacesClient.kind_for("cafe", %w[cafe food])
    assert_equal "beer", PlacesClient.kind_for("brewery")
    assert_equal "beer", PlacesClient.kind_for("brewpub")
    assert_equal "beer", PlacesClient.kind_for("pub")
    assert_equal "beer", PlacesClient.kind_for(nil, %w[point_of_interest beer_garden])
    assert_equal "coffee", PlacesClient.kind_for("coffee_shop", %w[coffee_shop bar])
    assert_nil PlacesClient.kind_for("restaurant", %w[restaurant food])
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
