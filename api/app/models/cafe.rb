class Cafe < ApplicationRecord
  # Peso del promedio bayesiano: cuántas calificaciones "imaginarias" con el promedio de la ciudad.
  BAYES_WEIGHT = 5
  DEFAULT_MEAN = 4.0
  # Tipo de lugar. Cada tipo tiene su propio ranking por ciudad.
  KINDS = %w[coffee beer].freeze
  DEFAULT_KIND = "coffee"
  # Ciudad de un alta manual cuando no hay ningún lugar de Google cerca.
  OTHER_CITY = "otra"
  # Hasta dónde buscamos un lugar de Google para copiarle la ciudad a un alta manual.
  CITY_LOOKUP_RADIUS_M = 30_000

  # Google dice que el lugar no es café ni cerveza (solo con `strict_kind: true`).
  class NotABrewPlace < StandardError; end

  belongs_to :created_by, class_name: "User", optional: true
  # Dueño aprobado (reclamó el lugar y un admin lo confirmó).
  belongs_to :owner, class_name: "User", optional: true
  has_many :claims, class_name: "CafeClaim", dependent: :destroy
  has_many :checkins, dependent: :destroy
  has_many :drinks, dependent: :destroy
  has_many :favorites, as: :favoritable, dependent: :delete_all
  has_many :mentions_received, class_name: "Mention", as: :mentionable, dependent: :delete_all

  normalizes :city, with: ->(city) { normalize_city(city) }
  normalizes :country_code, with: ->(code) { code.strip.upcase.presence }

  validates :name, presence: true, length: { maximum: 120 }
  validates :lat, numericality: { greater_than_or_equal_to: -90, less_than_or_equal_to: 90 }
  validates :lng, numericality: { greater_than_or_equal_to: -180, less_than_or_equal_to: 180 }
  validates :city, presence: true
  validates :google_place_id, uniqueness: true, allow_nil: true
  validates :kind, inclusion: { in: KINDS }
  validates :description, length: { maximum: 300 }
  validates :website, length: { maximum: 200 }
  validates :instagram, length: { maximum: 60 }
  validates :phone, length: { maximum: 30 }

  normalizes :description, :website, :instagram, :phone, with: ->(value) { value.strip.presence }

  # URL pública: /cafeterias/<slug> ("praga-cafe-tijuana"). Se fija al crear y no cambia (los links compartidos
  # siguen sirviendo aunque el dueño le cambie el nombre).
  SLUG_MAX = 80
  validates :slug, presence: true, uniqueness: true, on: :update
  before_validation :assign_slug, on: :create

  # @handle para mencionarlo ("@cafe-imelda"): ver Handle. Se fija al crear y no cambia.
  validates :handle, presence: true, uniqueness: true, on: :update
  before_validation :assign_handle, on: :create

  scope :in_city, ->(city) { where(city: normalize_city(city)) }
  scope :of_kind, ->(kind) { kind.present? ? where(kind: kind) : all }
  # El id desempata para que el orden (y el rank) sea estable.
  scope :ranked, -> { where.not(score: nil).order(score: :desc, checkins_count: :desc, id: :asc) }

  # Cafeterías dentro de un cuadro de ~radius metros. Suficiente para el fallback cuando Google falla.
  scope :near, ->(lat, lng, radius = 1500) {
    lats, lngs = bounding_box(lat, lng, radius)
    where(lat: lats, lng: lngs)
  }

  # [rango de lat, rango de lng] del cuadro de ~radius metros alrededor de (lat, lng).
  def self.bounding_box(lat, lng, radius)
    lat = lat.to_f
    lng = lng.to_f
    dlat = radius / 111_000.0
    dlng = radius / (111_000.0 * Math.cos(lat * Math::PI / 180)).abs.clamp(1, Float::INFINITY)
    [ (lat - dlat)..(lat + dlat), (lng - dlng)..(lng + dlng) ]
  end

  # El lugar por su slug o, para apps y links anteriores, por su id numérico. 404 si no existe.
  def self.find_by_param!(param)
    param = param.to_s
    (param.match?(/\A\d+\z/) && find_by(id: param)) || find_by!(slug: param.downcase)
  end

  # "Praga Café", "Tijuana" → "praga-cafe-tijuana" (sin acentos, solo a-z0-9 y guiones).
  def self.slug_base(name, city_name = nil)
    base = [ name, city_name ].compact_blank.join(" ").parameterize.first(SLUG_MAX).delete_suffix("-")
    base = "lugar" if base.empty?
    # Un slug que solo son dígitos se confundiría con un id.
    base.match?(/\A\d+\z/) ? "lugar-#{base}" : base
  end

  # Busca la cafetería por place_id o la crea pidiendo los detalles a Google. Con `strict_kind`, si Google
  # no lo reconoce como café ni cerveza lanza NotABrewPlace en vez de darlo de alta como café.
  def self.from_place!(place_id, creator: nil, strict_kind: false)
    find_by(google_place_id: place_id) || begin
      place = PlacesClient.new.details(place_id)
      raise NotABrewPlace if strict_kind && place[:kind].nil?

      location = place[:city] ? place.slice(:city, :city_name, :country_code) : location_for(place[:lat], place[:lng])
      create!(
        google_place_id: place[:place_id],
        name: place[:name],
        address: place[:address],
        lat: place[:lat],
        lng: place[:lng],
        kind: place[:kind] || DEFAULT_KIND,
        created_by: creator,
        **location
      )
    end
  rescue ActiveRecord::RecordNotUnique
    find_by!(google_place_id: place_id)
  end

  # Llave de ciudad: minúsculas, sin acentos, espacios simples ("San José del Cabo" → "san jose del cabo").
  # Si la transliteración pierde letras (otro alfabeto), se queda el nombre en minúsculas.
  def self.normalize_city(name)
    name = name.to_s.unicode_normalize(:nfc).squish.downcase
    ascii = I18n.transliterate(name).downcase
    ascii.include?("?") ? name : ascii
  end

  # { city:, city_name:, country_code: } para un lugar sin datos de ciudad (alta manual): los del lugar de
  # Google más cercano en nuestra base a menos de CITY_LOOKUP_RADIUS_M; si no hay, "otra".
  def self.location_for(lat, lng)
    if lat && lng
      nearest = where.not(google_place_id: nil).where.not(city: OTHER_CITY).nearest_to(lat, lng, CITY_LOOKUP_RADIUS_M)
      return { city: nearest.city, city_name: nearest.city_name, country_code: nearest.country_code } if nearest
    end
    { city: OTHER_CITY, city_name: nil, country_code: nil }
  end

  # El lugar más cercano a (lat, lng) dentro de `radius` metros (o en cualquier lado si radius es nil).
  def self.nearest_to(lat, lng, radius = nil)
    lat = lat.to_f
    lng = lng.to_f
    scope = radius ? near(lat, lng, radius) : all
    cos = Math.cos(lat * Math::PI / 180).abs
    order_sql = sanitize_sql_array([ "power(cafes.lat - ?, 2) + power((cafes.lng - ?) * ?, 2), cafes.id", lat, lng, cos ])
    found = scope.order(Arel.sql(order_sql)).limit(radius ? 20 : 1).to_a
    found = found.select { _1.distance_to(lat, lng) <= radius } if radius
    found.min_by { [ _1.distance_to(lat, lng), _1.id ] }
  end

  # Lugares (con o sin calificaciones) a menos de `radius` metros, con su distancia: [[cafe, metros], ...].
  # Cuadro (bounding box) en SQL y luego la distancia exacta en Ruby; sin PostGIS.
  def self.within(lat, lng, radius)
    near(lat, lng, radius).to_a.filter_map do |cafe|
      distance = cafe.distance_to(lat, lng)
      [ cafe, distance ] if distance <= radius
    end
  end

  # Nombre de la zona: el city_name más común entre `cafes` (empate: el que sale primero); si no hay,
  # el del lugar más cercano a (lat, lng); nil si no hay ninguno.
  def self.area_name(cafes, lat: nil, lng: nil)
    names = cafes.filter_map(&:city_name)
    return names.tally.max_by { |name, count| [ count, -names.index(name) ] }.first if names.any?
    return unless lat && lng

    where.not(city_name: nil).nearest_to(lat, lng)&.city_name
  end

  # Promedio de la ciudad para ese tipo de lugar (el café y la cerveza no se califican igual).
  def self.city_mean(city, kind = DEFAULT_KIND)
    Rails.cache.fetch([ "city-mean", city, kind ], expires_in: 1.hour) do
      Checkin.by_active_users.joins(:cafe).where(cafes: { city: city, kind: kind }).average(:rating)&.to_f || DEFAULT_MEAN
    end
  end

  def self.bayesian_score(sum:, count:, mean:)
    return nil if count.zero?

    ((BAYES_WEIGHT * mean) + sum) / (BAYES_WEIGHT + count)
  end

  def recalculate_stats!
    count, sum, last = checkins.by_active_users.pick(Arel.sql("count(*)"), Arel.sql("coalesce(sum(rating), 0)"), Arel.sql("max(created_at)"))
    sum = sum.to_f
    update_columns(
      checkins_count: count,
      ratings_sum: sum,
      rating_avg: count.zero? ? nil : (sum / count).round(2),
      score: self.class.bayesian_score(sum: sum, count: count, mean: self.class.city_mean(city, kind))&.round(3),
      last_checkin_at: last,
      updated_at: Time.current
    )
  end

  # Posición en el ranking de su ciudad y tipo (mismo orden que `ranked`); nil si aún no tiene score.
  def rank
    return if score.nil?

    ahead = self.class.in_city(city).where(kind: kind).where.not(score: nil)
      .where("(score, checkins_count, -id) > (?, ?, ?)", score, checkins_count, -id)
    ahead.count + 1
  end

  # Foto del check-in más reciente de esta cafetería (solo de cuentas públicas: la portada la ve todo el mundo).
  def latest_photo
    self.class.latest_photos([ id ])[id]
  end

  # { cafe_id => attachment } con la foto más reciente de cada cafetería, en una sola consulta.
  def self.latest_photos(cafe_ids)
    Checkin.by_active_users.shared_with(nil).joins(:photo_attachment).where(cafe_id: cafe_ids)
      .select("DISTINCT ON (checkins.cafe_id) checkins.*").order(:cafe_id, id: :desc)
      .includes(photo_attachment: :blob)
      .to_h { [ _1.cafe_id, _1.photo ] }
  end

  # Recorre cafeterías ya ordenadas con `ranked` y regresa el rank de cada una dentro de su tipo.
  def self.ranks_by_kind(cafes)
    counters = Hash.new(0)
    cafes.to_h { [ _1.id, counters[_1.kind] += 1 ] }
  end

  # { cafe_id => rank } para cafeterías de cualquier ciudad y tipo, en una sola consulta (mismo orden que
  # `ranked` dentro de cada ciudad y tipo). Las que no tienen score no salen.
  def self.ranks_for(cafes)
    scored = cafes.select(&:score)
    return {} if scored.empty?

    groups = scored.map { [ _1.city, _1.kind ] }.uniq
    pairs = groups.map { |c, k| sanitize_sql_array([ "(?, ?)", c, k ]) }.join(", ")
    positions = where.not(score: nil).where("(cafes.city, cafes.kind) IN (#{pairs})")
      .select(:id, "row_number() OVER (PARTITION BY city, kind ORDER BY score DESC, checkins_count DESC, id ASC) AS position")
    from(positions, :cafes).where(id: scored.map(&:id)).pluck(:id, :position).to_h
  end

  # Lugares cuyo nombre contiene `query`, sin importar acentos ni mayúsculas (sin extensiones de Postgres).
  def self.name_matching(query)
    phrase = Drink.normalize_name(query)
    return none if phrase.empty?

    where("translate(lower(cafes.name), 'áàäâéèëêíìïîóòöôúùüûñç', 'aaaaeeeeiiiioooouuuunc') LIKE ?", "%#{sanitize_sql_like(phrase)}%")
  end

  # Borra el lugar con sus check-ins (y sus fotos, likes y avisos), bebidas, favoritos y reclamos. Los
  # check-ins se borran sin recalcular uno por uno; al final se recalculan una vez los usuarios afectados.
  def destroy_with_content!
    user_ids = checkins.distinct.pluck(:user_id)
    transaction do
      checkins.includes(photo_attachment: :blob).find_each do |checkin|
        checkin.skip_stats = true
        checkin.destroy!
      end
      destroy!
      User.where(id: user_ids).find_each(&:refresh_counts!)
    end
  end

  # Puede editar los datos del lugar: su dueño, un admin o, mientras no tenga dueño, quien lo dio de alta a mano.
  # Los que vienen de Google no: `created_by` ahí es solo la primera persona que lo calificó o lo agregó.
  def editable_by?(user)
    return false unless user
    return true if user.admin?

    owner_id.present? ? owner_id == user.id : added_by_hand_by?(user)
  end

  def added_by_hand_by?(user)
    google_place_id.nil? && created_by_id.present? && created_by_id == user.id
  end

  def distance_to(lat, lng)
    Geo.distance_m(lat, lng, self.lat, self.lng)
  end

  private
    def assign_handle
      self.handle = handle.presence&.downcase || Handle.free_place_handle(name)
    end

    # Slug libre: el base y, si ya existe, -2, -3… (el índice único atrapa la carrera al guardar).
    def assign_slug
      return if slug.present?

      base = self.class.slug_base(name, city_name)
      taken = self.class.where("slug = :base OR slug LIKE :like", base: base, like: "#{self.class.sanitize_sql_like(base)}-%").pluck(:slug).to_set
      self.slug = base
      n = 1
      self.slug = "#{base}-#{n += 1}" while taken.include?(slug)
    end
end
