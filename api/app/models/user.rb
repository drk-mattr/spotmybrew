class User < ApplicationRecord
  USERNAME_FORMAT = /\A[a-z0-9_]{3,20}\z/
  # Chocan con rutas (/v1/users/search).
  RESERVED_USERNAMES = %w[search].freeze

  has_many :sessions, dependent: :destroy
  has_many :checkins, dependent: :destroy
  has_many :active_follows, class_name: "Follow", foreign_key: :follower_id, dependent: :destroy, inverse_of: :follower
  has_many :passive_follows, class_name: "Follow", foreign_key: :followed_id, dependent: :destroy, inverse_of: :followed
  has_many :following, through: :active_follows, source: :followed
  has_many :followers, through: :passive_follows, source: :follower
  has_many :notifications, foreign_key: :recipient_id, dependent: :delete_all, inverse_of: :recipient
  has_many :active_blocks, class_name: "Block", foreign_key: :blocker_id, dependent: :delete_all, inverse_of: :blocker
  has_many :passive_blocks, class_name: "Block", foreign_key: :blocked_id, dependent: :delete_all, inverse_of: :blocked
  has_many :reports, foreign_key: :reporter_id, dependent: :delete_all, inverse_of: :reporter
  has_many :reports_against, class_name: "Report", as: :target, dependent: :delete_all
  has_many :likes, dependent: :destroy
  has_many :favorites, dependent: :delete_all
  has_many :sent_notifications, class_name: "Notification", foreign_key: :actor_id, dependent: :delete_all, inverse_of: :actor
  has_many :cafe_claims, dependent: :destroy
  has_many :owned_cafes, class_name: "Cafe", foreign_key: :owner_id, dependent: :nullify, inverse_of: :owner

  # Cuadrada 400×400 en JPEG (también convierte HEIC/WEBP).
  has_one_attached :avatar do |attachable|
    attachable.variant :thumb, resize_to_fill: [ 400, 400 ], format: :jpeg, saver: { quality: 85 }
  end

  normalizes :email, with: ->(email) { email.strip.downcase }
  normalizes :username, with: ->(username) { username.strip.downcase.delete_prefix("@") }

  validates :email, presence: true, uniqueness: true, format: { with: URI::MailTo::EMAIL_REGEXP }
  validates :username, uniqueness: true, format: { with: USERNAME_FORMAT, message: "debe tener de 3 a 20 letras, números o _" }, allow_nil: true
  validates :username, exclusion: { in: RESERVED_USERNAMES, message: "no está disponible" }, allow_nil: true
  validates :display_name, length: { maximum: 60 }
  validate :avatar_is_an_image

  before_save :set_normalized_display_name, if: :display_name_changed?

  # Amigos = follow mutuo. Una consulta: los que me siguen y a quienes yo también sigo.
  scope :friends_of, ->(user) {
    joins(:active_follows).where(follows: { followed_id: user.id })
      .where(id: Follow.where(follower_id: user.id).select(:followed_id))
  }

  # Personas cuyo username o nombre contiene `query` (sin acentos ni mayúsculas; "@ana" = "ana").
  scope :matching, ->(query) {
    phrase = Drink.normalize_name(query).delete_prefix("@").strip
    next none if phrase.empty?

    like = "%#{sanitize_sql_like(phrase)}%"
    where("users.username LIKE :q OR users.normalized_display_name LIKE :q", q: like)
  }

  scope :banned, -> { where.not(banned_at: nil) }
  scope :not_banned, -> { where(banned_at: nil) }

  # Sin los usuarios suspendidos ni (con sesión) los que `viewer` bloqueó o lo bloquearon.
  scope :without_blocks_with, ->(viewer) {
    next not_banned unless viewer

    not_banned.where.not(id: Block.where(blocker_id: viewer.id).select(:blocked_id))
      .where.not(id: Block.where(blocked_id: viewer.id).select(:blocker_id))
  }

  # Emails de ADMIN_EMAILS (separados por comas, sin distinguir mayúsculas).
  def self.admin_emails
    ENV["ADMIN_EMAILS"].to_s.split(",").map { _1.strip.downcase }.reject(&:empty?)
  end

  # Se vuelve admin si su email está en ADMIN_EMAILS. Sacarlo de la lista no le quita el admin.
  def promote_admin_from_env!
    update_column(:admin, true) if !admin? && email.to_s.downcase.in?(self.class.admin_emails)
    self
  end

  def banned?
    banned_at.present?
  end

  # Suspende la cuenta: se borran sus sesiones y su contenido deja de verse (como un bloqueo global);
  # los lugares y bebidas donde calificó se recalculan sin sus check-ins.
  def ban!
    transaction do
      update_columns(banned_at: Time.current, updated_at: Time.current)
      sessions.delete_all
      recalculate_rated_stats!
    end
  end

  def unban!
    transaction do
      update_columns(banned_at: nil, updated_at: Time.current)
      recalculate_rated_stats!
    end
  end

  def following?(other)
    active_follows.exists?(followed_id: other.id)
  end

  def blocking?(other)
    active_blocks.exists?(blocked_id: other.id)
  end

  # Ids de los usuarios que bloqueé (subconsulta, para excluir su contenido de lo que veo).
  def blocked_ids
    active_blocks.select(:blocked_id)
  end

  def refresh_counts!
    update_columns(
      checkins_count: checkins.count,
      cafes_count: checkins.distinct.count(:cafe_id),
      updated_at: Time.current
    )
  end

  # Borra la cuenta y todo lo suyo para siempre (Apple 5.1.1(v)): sesiones, check-ins con sus fotos,
  # follows y avisos en los dos sentidos y códigos de acceso. Los lugares y bebidas que dio de alta se quedan
  # sin autor. Los check-ins se borran uno por uno (para purgar fotos) sin recalcular en cada uno; al final
  # se recalcula una sola vez cada lugar y bebida afectados.
  def destroy_account!
    cafe_ids = checkins.distinct.pluck(:cafe_id)
    drink_ids = checkins.where.not(drink_id: nil).distinct.pluck(:drink_id)

    transaction do
      checkins.includes(photo_attachment: :blob).find_each do |checkin|
        checkin.skip_stats = true
        checkin.destroy!
      end
      Cafe.where(created_by_id: id).update_all(created_by_id: nil)
      Drink.where(created_by_id: id).update_all(created_by_id: nil)
      LoginCode.where(email: email).delete_all
      destroy!

      Cafe.where(id: cafe_ids).find_each(&:recalculate_stats!)
      Drink.where(id: drink_ids).find_each(&:recalculate_stats!)
    end
  end

  # Recalcula los lugares y bebidas donde calificó (al banear o desbanear).
  def recalculate_rated_stats!
    Cafe.where(id: checkins.select(:cafe_id)).find_each(&:recalculate_stats!)
    Drink.where(id: checkins.where.not(drink_id: nil).select(:drink_id)).find_each(&:recalculate_stats!)
  end

  private
    def set_normalized_display_name
      self.normalized_display_name = display_name.present? ? Drink.normalize_name(display_name) : nil
    end

    def avatar_is_an_image
      return unless avatar.attached?

      unless avatar.blob.content_type.in?(Checkin::PHOTO_TYPES)
        errors.add(:avatar, "debe ser JPG, PNG, WEBP o HEIC")
      end
      errors.add(:avatar, "pesa más de 10 MB") if avatar.blob.byte_size > Checkin::PHOTO_MAX_BYTES
    end
end
