class User < ApplicationRecord
  USERNAME_FORMAT = /\A[a-z0-9_]{3,20}\z/

  has_many :sessions, dependent: :destroy
  has_many :checkins, dependent: :destroy
  has_many :active_follows, class_name: "Follow", foreign_key: :follower_id, dependent: :destroy, inverse_of: :follower
  has_many :passive_follows, class_name: "Follow", foreign_key: :followed_id, dependent: :destroy, inverse_of: :followed
  has_many :following, through: :active_follows, source: :followed
  has_many :followers, through: :passive_follows, source: :follower
  has_many :notifications, foreign_key: :recipient_id, dependent: :delete_all, inverse_of: :recipient

  has_one_attached :avatar do |attachable|
    attachable.variant :thumb, resize_to_fill: [ 256, 256 ]
  end

  normalizes :email, with: ->(email) { email.strip.downcase }
  normalizes :username, with: ->(username) { username.strip.downcase.delete_prefix("@") }

  validates :email, presence: true, uniqueness: true, format: { with: URI::MailTo::EMAIL_REGEXP }
  validates :username, uniqueness: true, format: { with: USERNAME_FORMAT, message: "debe tener de 3 a 20 letras, números o _" }, allow_nil: true
  validates :display_name, length: { maximum: 60 }
  validate :avatar_is_an_image

  # Amigos = follow mutuo. Una consulta: los que me siguen y a quienes yo también sigo.
  scope :friends_of, ->(user) {
    joins(:active_follows).where(follows: { followed_id: user.id })
      .where(id: Follow.where(follower_id: user.id).select(:followed_id))
  }

  def following?(other)
    active_follows.exists?(followed_id: other.id)
  end

  def refresh_counts!
    update_columns(
      checkins_count: checkins.count,
      cafes_count: checkins.distinct.count(:cafe_id),
      updated_at: Time.current
    )
  end

  private
    def avatar_is_an_image
      return unless avatar.attached?

      unless avatar.blob.content_type.in?(Checkin::PHOTO_TYPES)
        errors.add(:avatar, "debe ser JPG, PNG o HEIC")
      end
      errors.add(:avatar, "pesa más de 10 MB") if avatar.blob.byte_size > Checkin::PHOTO_MAX_BYTES
    end
end
