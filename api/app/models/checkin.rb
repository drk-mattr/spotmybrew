class Checkin < ApplicationRecord
  PHOTO_TYPES = %w[image/jpeg image/png image/heic image/heif image/webp].freeze
  PHOTO_MAX_BYTES = 10.megabytes
  COOLDOWN = 1.hour

  belongs_to :user
  belongs_to :cafe
  # `drink` es el texto que escribió el usuario (se conserva); menu_drink es la bebida del menú del lugar.
  belongs_to :menu_drink, class_name: "Drink", foreign_key: :drink_id, optional: true, inverse_of: :checkins

  # Los reportes se quedan al borrar el check-in (el admin los ve con target null).
  has_many :reports, as: :target, dependent: nil
  has_many :likes, dependent: :delete_all
  has_many :notifications, as: :subject, dependent: :delete_all

  has_one_attached :photo do |attachable|
    attachable.variant :display, resize_to_limit: [ 1200, 1200 ], format: :jpeg, saver: { quality: 82 }
  end

  validates :rating, presence: true
  validate :rating_in_half_steps
  validates :drink, length: { maximum: 60 }
  validates :note, length: { maximum: 500 }
  validate :one_per_cafe_per_cooldown, on: :create
  validate :photo_is_an_image

  before_create :link_menu_drink
  after_create :refresh_stats
  after_destroy :refresh_stats

  # Al borrar una cuenta se recalculan los lugares y bebidas una sola vez al final.
  attribute :skip_stats, :boolean, default: false

  # Sin los check-ins de usuarios suspendidos (no cuentan en promedios ni se ven en ningún lado).
  scope :by_active_users, -> { where.not(user_id: User.banned.select(:id)) }
  # Sin los de usuarios suspendidos ni (con sesión) los de usuarios que `viewer` bloqueó.
  scope :visible_to, ->(viewer) { viewer ? by_active_users.where.not(user_id: viewer.blocked_ids) : by_active_users }
  scope :newest_first, -> { order(id: :desc) }
  scope :with_includes, -> { includes(:cafe, user: { avatar_attachment: :blob }, photo_attachment: :blob) }

  def refresh_likes_count!
    update_columns(likes_count: likes.count)
  end

  # Ids (Set) de los check-ins de esta lista a los que `user` dio like; una consulta para toda la página.
  def self.liked_ids(user, checkins)
    return Set.new if user.nil? || checkins.empty?

    Like.where(user_id: user.id, checkin_id: checkins.map(&:id)).pluck(:checkin_id).to_set
  end

  private
    def rating_in_half_steps
      return if rating.blank?

      value = rating.to_d
      unless value.between?(0.5, 5) && (value * 2) == (value * 2).floor
        errors.add(:rating, "debe ir de 0.5 a 5 en medias estrellas")
      end
    end

    # Una calificación por bebida por lugar cada hora: puedes calificar el latte y luego el té
    # en el mismo lugar, pero no la misma bebida dos veces seguidas. Sin bebida cuenta como una más.
    def one_per_cafe_per_cooldown
      return unless user && cafe

      mine = Drink.normalize_name(drink.to_s)
      recent = Checkin.where(user: user, cafe: cafe).where("created_at > ?", COOLDOWN.ago).pluck(:drink)
      return unless recent.any? { |other| Drink.normalize_name(other.to_s) == mine }

      if mine.empty?
        errors.add(:base, "Ya calificaste este lugar hace menos de una hora. Elige qué tomaste para calificar otra bebida")
      else
        errors.add(:base, "Ya calificaste #{drink.squish} aquí hace menos de una hora")
      end
    end

    def photo_is_an_image
      return unless photo.attached?

      errors.add(:photo, "debe ser JPG, PNG, WEBP o HEIC") unless photo.blob.content_type.in?(PHOTO_TYPES)
      errors.add(:photo, "pesa más de 10 MB") if photo.blob.byte_size > PHOTO_MAX_BYTES
    end

    def link_menu_drink
      return if menu_drink || drink.blank?
      return unless drink.squish.length.in?(Drink::NAME_LENGTH)

      self.menu_drink = Drink.find_or_add!(cafe, drink, user: user)
    end

    def refresh_stats
      return if skip_stats

      cafe.recalculate_stats! unless cafe.destroyed?
      menu_drink.recalculate_stats! if menu_drink && !menu_drink.destroyed?
      user.refresh_counts! unless user.destroyed?
    end
end
