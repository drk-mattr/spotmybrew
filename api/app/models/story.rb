# Story: foto o video corto (≤ 30 s) que dura 24 h. Solo la ven usuarios con sesión, sin bloqueos de por medio
# y si el autor no está suspendido. Al expirar sale del rail y de todo lo público, pero no se borra: queda en el
# Archivo de su autor (solo él la ve) hasta que él o un admin la borren (con su media en R2).
class Story < ApplicationRecord
  MEDIA_TYPES = %w[photo video].freeze
  LIFETIME = 24.hours
  VIDEO_MAX_MS = 30_000
  CAPTION_MAX = 200

  belongs_to :user
  belongs_to :cafe, optional: true
  has_many :views, class_name: "StoryView", dependent: :delete_all
  has_many :reports, as: :target, dependent: nil
  # Al borrar la story se va de sus destacadas (FK en cascada); si era portada, pasa a la primera que quede.
  has_many :highlight_items, dependent: nil

  has_one_attached :media do |attachable|
    attachable.variant :display, resize_to_limit: [ 1080, 1920 ], format: :jpeg, saver: { quality: 82 }
    attachable.variant :thumb, resize_to_fill: [ 300, 300 ], format: :jpeg, saver: { quality: 80 }
  end
  has_one_attached :poster do |attachable|
    attachable.variant :display, resize_to_limit: [ 1080, 1920 ], format: :jpeg, saver: { quality: 80 }
    attachable.variant :thumb, resize_to_fill: [ 300, 300 ], format: :jpeg, saver: { quality: 80 }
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
  before_destroy -> { @covered_highlight_ids = Highlight.where(cover_story_id: id).pluck(:id) }
  after_destroy -> { Highlight.where(id: @covered_highlight_ids).find_each(&:ensure_cover!) if @covered_highlight_ids.present? }

  scope :live, -> { where(expires_at: Time.current..) }
  scope :expired, -> { where(expires_at: ...Time.current) }
  # Vivas, de autores no suspendidos, sin bloqueo en ninguna dirección con `viewer` y que `viewer` puede ver
  # por privacidad (v10).
  scope :visible_to, ->(viewer) { live.where(user_id: User.content_visible_to(viewer).select(:id)) }
  scope :with_includes, -> { includes(:cafe, :highlight_items, user: { avatar_attachment: :blob }, media_attachment: :blob, poster_attachment: :blob) }

  def live? = expires_at.future?
  def video? = media_type == "video"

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
