require "test_helper"

class FollowTest < ActiveSupport::TestCase
  test "no te puedes seguir a ti mismo" do
    user = create_user
    refute Follow.new(follower: user, followed: user).valid?
  end

  test "no se duplica" do
    a = create_user
    b = create_user(email: "ana@example.com", username: "ana")
    Follow.create!(follower: a, followed: b)
    refute Follow.new(follower: a, followed: b).valid?
  end
end
