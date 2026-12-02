require "test_helper"

class CafeCityTest < ActiveSupport::TestCase
  test "normaliza la llave de ciudad: minúsculas, sin acentos, espacios simples" do
    assert_equal "san jose del cabo", Cafe.normalize_city("  San  José del Cabo ")
    assert_equal "sao paulo", Cafe.normalize_city("São Paulo")
    assert_equal "tijuana", Cafe.normalize_city("TIJUANA")
    # Otro alfabeto: se queda como viene, en minúsculas.
    assert_equal "東京", Cafe.normalize_city("東京")

    cafe = Cafe.create!(name: "X", lat: 19.43, lng: -99.13, city: "Ciudad de México")
    assert_equal "ciudad de mexico", cafe.city
    assert_equal cafe, Cafe.in_city("Ciudad de MÉXICO").first
  end

  test "city_from: locality, si no administrative_area_level_2 y luego _1; country en mayúsculas" do
    locality = [ { "longText" => "Phoenix", "types" => %w[locality political] },
                 { "longText" => "Estados Unidos", "shortText" => "US", "types" => %w[country political] } ]
    assert_equal({ city: "phoenix", city_name: "Phoenix", country_code: "US" }, PlacesClient.city_from(locality))

    level2 = [ { "longText" => "Mexicali", "types" => %w[administrative_area_level_2] },
               { "longText" => "Baja California", "types" => %w[administrative_area_level_1] },
               { "shortText" => "mx", "types" => %w[country] } ]
    assert_equal({ city: "mexicali", city_name: "Mexicali", country_code: "MX" }, PlacesClient.city_from(level2))

    level1 = [ { "longText" => "Querétaro", "types" => %w[administrative_area_level_1] } ]
    assert_equal({ city: "queretaro", city_name: "Querétaro", country_code: nil }, PlacesClient.city_from(level1))

    assert_equal({ city: nil, city_name: nil, country_code: nil }, PlacesClient.city_from(nil))
  end

  test "location_for copia la ciudad del lugar de Google más cercano a menos de 30 km; si no, otra" do
    Cafe.create!(name: "Cartel", google_place_id: "p1", lat: 33.4484, lng: -112.0740, city: "phoenix", city_name: "Phoenix", country_code: "US")
    Cafe.create!(name: "Tempe", google_place_id: "p2", lat: 33.4255, lng: -111.9400, city: "tempe", city_name: "Tempe", country_code: "US")
    # Manual (sin Google) justo al lado: no cuenta.
    Cafe.create!(name: "Manual", lat: 33.4300, lng: -111.9500, city: "otra")

    assert_equal({ city: "tempe", city_name: "Tempe", country_code: "US" }, Cafe.location_for(33.4290, -111.9450))
    assert_equal({ city: "phoenix", city_name: "Phoenix", country_code: "US" }, Cafe.location_for(33.4600, -112.0800))
    # Tucson está a ~170 km.
    assert_equal({ city: "otra", city_name: nil, country_code: nil }, Cafe.location_for(32.2226, -110.9747))
  end

  test "rank sigue siendo por ciudad y tipo" do
    phx = Cafe.create!(name: "Phx", lat: 33.4484, lng: -112.0740, city: "phoenix")
    tj = create_cafe
    Checkin.create!(user: create_user, cafe: tj, rating: 5)
    Checkin.create!(user: create_user(email: "b@example.com", username: "bbb"), cafe: phx, rating: 3)
    assert_equal 1, tj.reload.rank
    assert_equal 1, phx.reload.rank
  end
end
