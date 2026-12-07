require "test_helper"

class PushDeliveryTest < ActiveSupport::TestCase
  setup do
    @rafa = create_user
    @device = Device.create!(user: @rafa, token: "tok", platform: "ios")
  end

  def delivery(age)
    PushDelivery.create!(user: @rafa, device: @device, platform: "ios", status: "sent", kind: "test").tap { _1.update_columns(created_at: age.ago) }
  end

  test "la limpieza borra solo lo de más de 90 días y como mucho una vez por hora" do
    old = Array.new(3) { delivery(91.days) }
    keep = [ delivery(89.days), delivery(1.minute) ]

    assert_equal 3, PushDelivery.cleanup_old!
    assert_equal keep.map(&:id).sort, PushDelivery.pluck(:id).sort
    assert old.none? { PushDelivery.exists?(_1.id) }

    delivery(100.days)
    assert_equal 0, PushDelivery.cleanup_old!, "dentro de la hora no vuelve a correr"
    travel 61.minutes do
      assert_equal 1, PushDelivery.cleanup_old!
    end
  end

  test "borra en lotes" do
    stub_const(PushDelivery, :CLEANUP_BATCH, 2) do
      Array.new(5) { delivery(120.days) }
      assert_equal 5, PushDelivery.cleanup_old!
      assert_equal 0, PushDelivery.count
    end
  end

  test "enviar un push dispara la limpieza" do
    delivery(95.days)
    Push.deliver(@device, Push::Message.new(title: "t", body: "b", badge: 0, data: {}), kind: "test")
    assert_equal [ "skipped" ], PushDelivery.pluck(:status), "queda solo el nuevo (sin APNs configurado)"
  end

  def stub_const(mod, name, value)
    old = mod.const_get(name)
    mod.send(:remove_const, name)
    mod.const_set(name, value)
    yield
  ensure
    mod.send(:remove_const, name)
    mod.const_set(name, old)
  end
end
