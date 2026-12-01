require "test_helper"

class DrinkTest < ActiveSupport::TestCase
  setup do
    @user = create_user
    @cafe = create_cafe
  end

  test "normaliza el nombre: sin acentos, minúsculas y sin espacios de más" do
    drink = Drink.create!(cafe: @cafe, name: "  Café   de Olla ")
    assert_equal "Café de Olla", drink.name
    assert_equal "cafe de olla", drink.normalized_name
    assert_equal "coffee", drink.category
  end

  test "la categoría sale del tipo de lugar" do
    tap = Cafe.create!(name: "Tap", lat: 32.5, lng: -117, city: "tijuana", kind: "beer")
    assert_equal "beer", Drink.create!(cafe: tap, name: "IPA").category
  end

  test "un nombre por lugar sin importar mayúsculas ni acentos" do
    Drink.create!(cafe: @cafe, name: "Café Latte")
    refute Drink.new(cafe: @cafe, name: "cafe LATTE").valid?
    assert Drink.new(cafe: create_cafe(name: "Otro", place_id: "otro"), name: "cafe latte").valid?
  end

  test "find_or_add! regresa la que ya existe" do
    first = Drink.find_or_add!(@cafe, "Latte")
    assert_equal first, Drink.find_or_add!(@cafe, " latte ")
    assert_equal 1, Drink.count
  end

  test "valida largo del nombre" do
    refute Drink.new(cafe: @cafe, name: "L").valid?
    refute Drink.new(cafe: @cafe, name: "L" * 61).valid?
  end

  test "un check-in con bebida crea y liga la bebida del lugar" do
    checkin = Checkin.create!(user: @user, cafe: @cafe, rating: 4, drink: "Honey Cinnamon Latte")
    drink = checkin.menu_drink
    assert_equal "Honey Cinnamon Latte", drink.name
    assert_equal "Honey Cinnamon Latte", checkin.drink
    assert_equal @user, drink.created_by
    assert_equal 1, drink.reload.checkins_count
    assert_equal 4.0, drink.rating_avg.to_f
  end

  test "stats de la bebida al crear y borrar check-ins" do
    ana = create_user(email: "ana@example.com", username: "ana")
    Checkin.create!(user: @user, cafe: @cafe, rating: 4, drink: "Latte")
    second = Checkin.create!(user: ana, cafe: @cafe, rating: 4.5, drink: "LATTÉ ")
    drink = Drink.sole
    assert_equal drink, second.menu_drink
    assert_equal 2, drink.reload.checkins_count
    assert_equal 4.25, drink.rating_avg.to_f

    second.destroy!
    assert_equal 1, drink.reload.checkins_count
    assert_equal 4.0, drink.rating_avg.to_f

    Checkin.where(user: @user).sole.destroy!
    assert_equal 0, drink.reload.checkins_count
    assert_nil drink.rating_avg
  end

  test "check-in sin bebida o con una de una letra no crea nada" do
    Checkin.create!(user: @user, cafe: @cafe, rating: 4)
    Checkin.create!(user: @user, cafe: create_cafe(name: "Otro", place_id: "otro"), rating: 4, drink: "X")
    assert_equal 0, Drink.count
  end

  test "matching pide todas las palabras sin importar orden, acentos ni mayúsculas" do
    honey = Drink.create!(cafe: @cafe, name: "Honey Cinnamon Latte")
    Drink.create!(cafe: @cafe, name: "Latte")
    Drink.create!(cafe: @cafe, name: "Café de Olla")

    assert_equal [ honey ], Drink.matching("honey cinnamon").to_a
    assert_equal [ honey ], Drink.matching("CINNAMON latte").to_a
    assert_equal [ honey ], Drink.matching("cinnamon honey").to_a
    assert_equal [ "Café de Olla" ], Drink.matching("cafe olla").map(&:name)
    assert_equal [ "Café de Olla" ], Drink.matching("CAFÉ").map(&:name)
    assert_empty Drink.matching("   ").to_a
    assert_empty Drink.matching("100%").to_a
  end
end
