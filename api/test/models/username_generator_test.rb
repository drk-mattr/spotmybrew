require "test_helper"

class UsernameGeneratorTest < ActiveSupport::TestCase
  test "listas: unas 100 palabras, sin repetir y en formato de username" do
    words = UsernameGenerator::COFFEE + UsernameGenerator::BEER
    assert_equal 100, words.size
    assert_equal words.size, words.uniq.size
    words.each { |w| assert_match(/\A[a-z0-9]+\z/, w) }
  end

  test "combina café con café o cerveza con cerveza, nunca mezcla" do
    200.times do |i|
      name = UsernameGenerator.combo(Random.new(i))
      assert_match User::USERNAME_FORMAT, name
      coffee = UsernameGenerator::COFFEE.permutation(2).any? { |a, b| "#{a}#{b}" == name }
      beer = UsernameGenerator::BEER.permutation(2).any? { |a, b| "#{a}#{b}" == name }
      assert coffee || beer, "#{name} no es café+café ni cerveza+cerveza"
    end
  end

  test "no repite un username ni un @ de lugar" do
    taken = UsernameGenerator.combo(Random.new(1))
    create_user(email: "a@example.com", username: taken)
    assert_not UsernameGenerator.available?(taken)
    10.times { assert_not_equal taken, UsernameGenerator.generate(random: Random.new(1)) }
  end

  test "cuenta nueva sin username recibe uno automático; elegir uno lo apaga" do
    user = User.create!(email: "nuevo@example.com")
    assert_match User::USERNAME_FORMAT, user.username
    assert user.username_generated?
    assert user.needs_username?
    assert_nil user.invite_url

    chosen = create_user(email: "b@example.com", username: "beto")
    assert_not chosen.username_generated?
    assert_not chosen.needs_username?
  end
end
