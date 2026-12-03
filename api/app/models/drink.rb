# Una bebida en el menú de un lugar ("Honey Cinnamon Latte" en Milo & Rocco). Nace con el primer check-in
# que la menciona o cuando alguien la agrega al menú; sus stats salen de los check-ins ligados.
class Drink < ApplicationRecord
  NAME_LENGTH = 2..60
  SEARCH_LIMIT = 50
  SUGGEST_LIMIT = 10

  belongs_to :cafe
  belongs_to :created_by, class_name: "User", optional: true
  has_many :checkins, inverse_of: :menu_drink, dependent: :nullify
  has_many :favorites, as: :favoritable, dependent: :delete_all

  normalizes :name, with: ->(name) { name.squish }

  before_validation :set_derived_fields

  validates :name, length: { in: NAME_LENGTH }
  validates :normalized_name, presence: true, uniqueness: { scope: :cafe_id }
  validates :category, inclusion: { in: Cafe::KINDS }

  scope :of_category, ->(kind) { kind.present? ? where(category: kind) : all }
  scope :popular, -> { order(checkins_count: :desc, id: :asc) }

  # Minúsculas, sin acentos y sin espacios de más: "  Café  de Olla " → "cafe de olla".
  def self.normalize_name(name)
    I18n.transliterate(name.to_s.squish).downcase.squish
  end

  # La bebida de ese lugar con ese nombre (sin importar mayúsculas ni acentos); la crea si no existe.
  def self.find_or_add!(cafe, name, user: nil)
    normalized = normalize_name(name)
    cafe.drinks.find_by(normalized_name: normalized) ||
      cafe.drinks.create_or_find_by!(normalized_name: normalized) do |drink|
        drink.name = name
        drink.created_by = user
      end
  end

  # Bebidas cuyo nombre contiene todas las palabras de `query`, mejor coincidencia primero:
  # nombre exacto, luego empieza con la frase, luego la contiene, luego solo tiene las palabras.
  def self.matching(query)
    phrase = normalize_name(query)
    words = phrase.split.uniq
    return none if words.empty?

    scope = words.reduce(all) { |s, word| s.where("drinks.normalized_name LIKE ?", "%#{sanitize_sql_like(word)}%") }
    scope.select("drinks.*", "#{match_quality_sql(phrase)} AS match_quality")
  end

  def self.match_quality_sql(phrase)
    escaped = sanitize_sql_like(phrase)
    sanitize_sql_array([
      "CASE WHEN drinks.normalized_name = ? THEN 0 WHEN drinks.normalized_name LIKE ? THEN 1 " \
      "WHEN drinks.normalized_name LIKE ? THEN 2 ELSE 3 END",
      phrase, "#{escaped}%", "%#{escaped}%"
    ])
  end

  def recalculate_stats!
    count, avg = checkins.by_active_users.pick(Arel.sql("count(*)"), Arel.sql("avg(rating)"))
    update_columns(checkins_count: count, rating_avg: avg&.round(2), updated_at: Time.current)
  end

  private
    def set_derived_fields
      self.normalized_name = self.class.normalize_name(name) if name
      self.category = cafe.kind if new_record? && cafe
    end
end
