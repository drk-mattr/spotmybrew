class Checkin < ApplicationRecord
  include Mentionable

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
  # Antes de borrar los comentarios, sus avisos (subject = el comentario).
  before_destroy :delete_comment_notifications
  has_many :comments, dependent: :delete_all
  has_many :reposts, dependent: :delete_all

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
  before_create { self.public_id ||= self.class.generate_public_id }
  after_create :refresh_stats
  after_save :sync_mentions, if: :saved_change_to_note?
  after_destroy :refresh_stats
  # Aviso "friend_post" a los amigos (follow mutuo) del autor, en segundo plano.
  after_create_commit -> { FriendPostJob.perform_later(id) }

  # Id público y opaco para links (?checkin=<public_id>): 10 caracteres base58, no deja adivinar ni contar.
  PUBLIC_ID_ALPHABET = "123456789ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz".chars.freeze
  def self.generate_public_id
    Array.new(10) { PUBLIC_ID_ALPHABET[SecureRandom.random_number(PUBLIC_ID_ALPHABET.size)] }.join
  end

  # Por public_id o, para apps y links anteriores, por id numérico (sobre el scope actual).
  def self.find_by_param!(param)
    param = param.to_s
    (param.match?(/\A\d+\z/) && find_by(id: param)) || find_by!(public_id: param)
  end

  # Al borrar una cuenta se recalculan los lugares y bebidas una sola vez al final.
  attribute :skip_stats, :boolean, default: false

  # Sin los check-ins de usuarios suspendidos (no cuentan en promedios ni se ven en ningún lado).
  scope :by_active_users, -> { where.not(user_id: User.banned.select(:id)) }
  # De cuentas que `viewer` puede ver por privacidad (v10): públicas, la suya, las que sigue (admins: todas).
  # Los promedios, conteos y score de lugares y bebidas NO usan esto: ahí cuentan todas (anónimas).
  scope :shared_with, ->(viewer) { viewer&.admin? ? all : where(user_id: User.sharing_with(viewer).select(:id)) }
  # Sin los de usuarios suspendidos, (con sesión) los de usuarios que `viewer` bloqueó ni los de cuentas
  # privadas que no sigue.
  scope :visible_to, ->(viewer) {
    (viewer ? by_active_users.where.not(user_id: viewer.blocked_ids) : by_active_users).shared_with(viewer)
  }
  scope :newest_first, -> { order(id: :desc) }
  scope :with_includes, -> { includes(:cafe, user: { avatar_attachment: :blob }, photo_attachment: :blob).preload(mentions: :mentionable) }
  # Sin los de usuarios suspendidos, los de usuarios con bloqueo de por medio (en cualquier dirección) ni los
  # de cuentas privadas que `viewer` no sigue.
  scope :visible_both_ways, ->(viewer) { where(user_id: User.content_visible_to(viewer).select(:id)) }

  def refresh_likes_count!
    update_columns(likes_count: likes.count)
  end

  def refresh_comments_count!
    update_columns(comments_count: comments.count)
  end

  def refresh_reposts_count!
    update_columns(reposts_count: reposts.count)
  end

  # Ids (Set) de los check-ins de esta lista a los que `user` dio like; una consulta para toda la página.
  def self.liked_ids(user, checkins)
    return Set.new if user.nil? || checkins.empty?

    Like.where(user_id: user.id, checkin_id: checkins.map(&:id)).pluck(:checkin_id).to_set
  end

  # Ids (Set) de los check-ins de esta lista que `user` reposteó.
  def self.reposted_ids(user, checkins)
    return Set.new if user.nil? || checkins.empty?

    Repost.where(user_id: user.id, checkin_id: checkins.map(&:id)).pluck(:checkin_id).to_set
  end

  # `liked` y `reposted` de una página para ApiJson.checkin (vacío sin sesión).
  def self.viewer_flags(user, checkins)
    return {} unless user

    { liked_ids: liked_ids(user, checkins), reposted_ids: reposted_ids(user, checkins) }
  end

  private
    def delete_comment_notifications
      Notification.where(subject_type: "Comment", subject_id: comments.select(:id)).delete_all
      Mention.where(subject_type: "Comment", subject_id: comments.select(:id)).delete_all
    end

    def mention_text = note
    def mention_author = user

    # A quien mencionaron en la nota (o al dueño del lugar mencionado), si puede ver la calificación.
    def notify_mentions(mentions)
      Mention.recipients(mentions).each do |recipient|
        next unless Checkin.visible_to(recipient).exists?(id: id)

        Notification.deliver(recipient: recipient, actor: user, kind: "mention", subject: self, dedupe_window: nil)
      end
    end

    def rating_in_half_steps
      return if rating.blank?

      value = rating.to_d
      unless value.between?(0.5, 5) && (value * 2) == (value * 2).floor
        errors.add(:rating, :half_steps)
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
        errors.add(:base, :already_rated_place)
      else
        errors.add(:base, :already_rated_drink, drink: drink.squish)
      end
    end

    def photo_is_an_image
      return unless photo.attached?

      errors.add(:photo, :image_type) unless photo.blob.content_type.in?(PHOTO_TYPES)
      errors.add(:photo, :too_heavy) if photo.blob.byte_size > PHOTO_MAX_BYTES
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
