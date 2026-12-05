# Story: foto o video corto (≤ 30 s) que dura 24 h. Solo la ven usuarios con sesión, sin bloqueos de por medio
# y si el autor no está suspendido. Nada expirado se regresa nunca; la purga (media en R2 y filas) corre en
# segundo plano: StoryPurgeJob, encolado de forma perezosa al publicar y al pedir el rail.
class Story < ApplicationRecord
  MEDIA_TYPES = %w[photo video].freeze
  LIFETIME = 24.hours
  # Las expiradas se borran (con su media y sus vistas) pasado este margen, salvo que tengan reportes abiertos.
  PURGE_AFTER = 24.hours
  VIDEO_MAX_MS = 30_000
  CAPTION_MAX = 200

  belongs_to :user
  belongs_to :cafe, optional: true
  has_many :views, class_name: "StoryView", dependent: :delete_all
  has_many :reports, as: :target, dependent: nil

  has_one_attached :media do |attachable|
    attachable.variant :display, resize_to_limit: [ 1080, 1920 ], format: :jpeg, saver: { quality: 82 }
  end
  has_one_attached :poster do |attachable|
    attachable.variant :display, resize_to_limit: [ 1080, 1920 ], format: :jpeg, saver: { quality: 80 }
  end

  normalizes :caption, with: ->(text) { text.to_s.strip.presence }
  normalizes :drink, with: ->(text) { text.to_s.squish.presence }

  validates :media_type, inclusion: { in: MEDIA_TYPES }
  validates :caption, length: { maximum: CAPTION_MAX }
  validates :drink, length: { maximum: 60 }
  validates :duration_ms, numericality: { only_integer: true, greater_than: 0, less_than_or_equal_to: VIDEO_MAX_MS }, allow_nil: true
  validate :media_matches_type, on: :create

  before_validation -> { self.expires_at ||= Time.current + LIFETIME }, on: :create
  after_create -> { StoryDailyStat.bump!(:stories) }

  scope :live, -> { where(expires_at: Time.current..) }
  # Vivas, de autores no suspendidos y sin bloqueo en ninguna dirección con `viewer`.
  scope :visible_to, ->(viewer) { live.where(user_id: User.without_blocks_with(viewer).select(:id)) }
  scope :with_includes, -> { includes(:cafe, user: { avatar_attachment: :blob }, media_attachment: :blob, poster_attachment: :blob) }

  def live? = expires_at.future?
  def video? = media_type == "video"

  # Borra (media incluida) las stories expiradas hace más de PURGE_AFTER que no tengan reportes abiertos.
  def self.purge_expired!
    reported = Report.where(target_type: "Story", reviewed_at: nil).select(:target_id)
    where(expires_at: ...PURGE_AFTER.ago).where.not(id: reported).find_each(&:destroy!)
  end

  # Encola la purga a lo más una vez cada PURGE_EVERY por proceso (es idempotente).
  PURGE_EVERY = 1.hour
  mattr_accessor :purge_enqueued_at

  def self.purge_later
    return if purge_enqueued_at && purge_enqueued_at > PURGE_EVERY.ago

    self.purge_enqueued_at = Time.current
    StoryPurgeJob.perform_later
  end

  def deletable_by?(viewer)
    viewer && (viewer.id == user_id || viewer.admin?)
  end

  private
    def media_matches_type
      return errors.add(:media, :blank) unless media.attached?

      blob = media.blob
      if video?
        errors.add(:media, :video_type) unless blob.content_type.in?(Message::VIDEO_TYPES)
        errors.add(:media, :video_too_heavy) if blob.byte_size > Message::VIDEO_MAX_BYTES
        errors.add(:duration_ms, :blank) if duration_ms.nil?
      else
        errors.add(:media, :image_type) unless blob.content_type.in?(Checkin::PHOTO_TYPES)
        errors.add(:media, :too_heavy) if blob.byte_size > Checkin::PHOTO_MAX_BYTES
      end
      if poster.attached?
        errors.add(:poster, :image_type) unless poster.blob.content_type.in?(Checkin::PHOTO_TYPES)
        errors.add(:poster, :too_heavy) if poster.blob.byte_size > Checkin::PHOTO_MAX_BYTES
      end
    end
end
