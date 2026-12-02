require "test_helper"

class CheckinTest < ActiveSupport::TestCase
  setup do
    @user = create_user
    @cafe = create_cafe
  end

  test "acepta medias estrellas de 0.5 a 5" do
    [ 0.5, 3, 4.5, 5 ].each_with_index do |rating, i|
      cafe = create_cafe(name: "Café #{i}", place_id: "p#{i}")
      assert Checkin.new(user: @user, cafe: cafe, rating: rating).valid?, "#{rating} debería ser válido"
    end
  end

  test "rechaza calificaciones fuera de rango o que no son medias" do
    [ 0, 4.3, 5.5, -1 ].each do |rating|
      refute Checkin.new(user: @user, cafe: @cafe, rating: rating).valid?, "#{rating} no debería ser válido"
    end
  end

  test "solo un check-in por cafetería por hora" do
    Checkin.create!(user: @user, cafe: @cafe, rating: 4)
    second = Checkin.new(user: @user, cafe: @cafe, rating: 5)
    refute second.valid?

    travel 61.minutes do
      assert Checkin.new(user: @user, cafe: @cafe, rating: 5).valid?
    end
  end

  test "en el mismo lugar se puede calificar otra bebida dentro de la hora" do
    Checkin.create!(user: @user, cafe: @cafe, rating: 4, drink: "Latte de miel y canela")

    assert Checkin.new(user: @user, cafe: @cafe, rating: 5, drink: "Té de limón").valid?

    same = Checkin.new(user: @user, cafe: @cafe, rating: 5, drink: "latte de MIEL y canéla")
    refute same.valid?
    assert_includes same.errors[:base].first, "hace menos de una hora"
  end

  test "actualiza contadores de la cafetería y del usuario" do
    Checkin.create!(user: @user, cafe: @cafe, rating: 4)
    @cafe.reload
    @user.reload

    assert_equal 1, @cafe.checkins_count
    assert_equal 4.0, @cafe.rating_avg.to_f
    assert_not_nil @cafe.score
    assert_equal 1, @user.checkins_count
    assert_equal 1, @user.cafes_count
  end
end
