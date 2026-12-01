class Checkin < ApplicationRecord
  PHOTO_TYPES = %w[image/jpeg image/png image/heic image/heif image/webp].freeze
  PHOTO_MAX_BYTES = 10.megabytes
  COOLDOWN = 1.hour

  belongs_to :user
  belongs_to :cafe

  has_one_attached :photo do |attachable|
    attachable.variant :display, resize_to_limit: [ 1200, 1200 ], format: :jpeg, saver: { quality: 82 }
  end

  validates :rating, presence: true
  validate :rating_in_half_steps
  validates :drink, length: { maximum: 60 }
  validates :note, length: { maximum: 500 }
  validate :one_per_cafe_per_cooldown, on: :create
  validate :photo_is_an_image

  after_create_commit :refresh_stats
  after_destroy_commit :refresh_stats

  scope :newest_first, -> { order(id: :desc) }
  scope :with_includes, -> { includes(:cafe, user: { avatar_attachment: :blob }, photo_attachment: :blob) }

  private
    def rating_in_half_steps
      return if rating.blank?

      value = rating.to_d
      unless value.between?(0.5, 5) && (value * 2) == (value * 2).floor
        errors.add(:rating, "debe ir de 0.5 a 5 en medias estrellas")
      end
    end

    def one_per_cafe_per_cooldown
      return unless user && cafe

      if Checkin.where(user: user, cafe: cafe).where("created_at > ?", COOLDOWN.ago).exists?
        errors.add(:base, "Ya calificaste esta cafetería hace menos de una hora")
      end
    end

    def photo_is_an_image
      return unless photo.attached?

      errors.add(:photo, "debe ser JPG, PNG, WEBP o HEIC") unless photo.blob.content_type.in?(PHOTO_TYPES)
      errors.add(:photo, "pesa más de 10 MB") if photo.blob.byte_size > PHOTO_MAX_BYTES
    end

    def refresh_stats
      cafe.recalculate_stats! unless cafe.destroyed?
      user.refresh_counts! unless user.destroyed?
    end
end
