require "test_helper"

class NotificationTest < ActiveSupport::TestCase
  setup do
    @rafa = create_user
    @ana = create_user(email: "ana@example.com", username: "ana")
  end

  test "seguir avisa a quien sigues" do
    assert_difference -> { @ana.notifications.count } => 1 do
      Follow.create!(follower: @rafa, followed: @ana)
    end
    notification = @ana.notifications.last
    assert_equal "follow", notification.kind
    assert_equal @rafa, notification.actor
    assert_nil notification.subject
    refute notification.read?
  end

  test "seguir, dejar de seguir y volver a seguir no duplica el aviso" do
    Follow.create!(follower: @rafa, followed: @ana)
    first = @ana.notifications.last

    travel 1.hour do
      Follow.find_by!(follower: @rafa, followed: @ana).destroy!
      assert_no_difference -> { Notification.count } do
        Follow.create!(follower: @rafa, followed: @ana)
      end
      assert_equal 1, @ana.notifications.unread.count
      assert_operator first.reload.updated_at, :>, first.created_at
    end
  end

  test "pasadas 24 horas sí vuelve a avisar" do
    Follow.create!(follower: @rafa, followed: @ana)
    travel 25.hours do
      Follow.find_by!(follower: @rafa, followed: @ana).destroy!
      assert_difference -> { @ana.notifications.count } => 1 do
        Follow.create!(follower: @rafa, followed: @ana)
      end
    end
  end

  test "otro actor sí crea su propio aviso" do
    luis = create_user(email: "luis@example.com", username: "luis")
    Follow.create!(follower: @rafa, followed: @ana)
    Follow.create!(follower: luis, followed: @ana)
    assert_equal 2, @ana.notifications.unread.count
  end

  test "no se avisa a uno mismo" do
    assert_nil Notification.deliver(recipient: @rafa, actor: @rafa, kind: "follow")
    assert_equal 0, Notification.count
  end

  test "kind desconocido no es válido" do
    refute Notification.new(recipient: @ana, actor: @rafa, kind: "otro").valid?
  end

  test "dejar de seguir no borra el aviso" do
    Follow.create!(follower: @rafa, followed: @ana)
    Follow.find_by!(follower: @rafa, followed: @ana).destroy!
    assert_equal 1, @ana.notifications.count
  end
end
