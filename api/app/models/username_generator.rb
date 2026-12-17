# @usuario automático para cuentas nuevas (Rafael, 2026-12-17): nadie se queda sin username. Se combinan dos
# palabras del mismo mundo, café con café ("cinnamonlatte") o cerveza con cerveza ("ipawestcoast"). La persona
# lo puede cambiar cuando quiera; mientras no lo elija, `username_generated` sigue prendido y las apps le
# siguen pidiendo "Elige tu @usuario" (con este de sugerencia).
module UsernameGenerator
  COFFEE = %w[
    latte espresso cortado mocha cappuccino americano macchiato flatwhite ristretto lungo
    affogato coldbrew frappe cafedeolla piloncillo cinnamon canela vanilla caramel hazelnut
    oatmilk crema arabica robusta geisha bourbon typica catuai chiapas veracruz
    oaxaca pourover chemex aeropress v60 moka frenchpress drip roast darkroast
    beans grinder barista tamper honey washed natural cacao matcha chai
  ].freeze

  BEER = %w[
    ipa hazy westcoast neipa doubleipa paleale lager pilsner stout porter
    amber brown red blonde wheat hefe witbier saison sour gose
    lambic kolsch bock dunkel marzen helles barleywine tripel dubbel quad
    session imperial hops malt barley citra mosaic simcoe galaxy cascade
    juicy dank crisp foam pint growler keg tap cask brewer
  ].freeze

  LISTS = [ COFFEE, BEER ].freeze
  ATTEMPTS = 25

  module_function

  # Un username libre (respeta formato, reservados y los @ de los lugares). `random` para pruebas.
  def generate(random: Random.new)
    ATTEMPTS.times do
      candidate = combo(random)
      return candidate if available?(candidate)
    end
    # Casi imposible: ~5,000 combinaciones. Si todas chocan, se le agrega número.
    loop do
      base = combo(random)[0, 16]
      candidate = "#{base}#{random.rand(100..9999)}"
      return candidate if available?(candidate)
    end
  end

  def combo(random)
    list = LISTS.sample(random: random)
    loop do
      first, second = list.sample(2, random: random)
      name = "#{first}#{second}"
      return name if name.match?(User::USERNAME_FORMAT)
    end
  end

  def available?(name)
    name.match?(User::USERNAME_FORMAT) &&
      !User::RESERVED_USERNAMES.include?(name) &&
      !User.exists?(username: name) &&
      !Cafe.exists?(handle: name)
  end
end
