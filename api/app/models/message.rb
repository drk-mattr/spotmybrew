# Mensaje del chat: texto, foto, video corto, calificación compartida, respuesta a una story o de sistema
# ("@ana agregó a @beto"). Borrar es suave: queda la fila con `deleted_at` y sin contenido.
class Message < ApplicationRecord
  include Mentionable

  KINDS = %w[text photo video checkin story_reply system].freeze
  SYSTEM_EVENTS = %w[created added removed left renamed avatar].freeze
  BODY_MAX = 2000
  VIDEO_TYPES = %w[video/mp4 video/quicktime].freeze
  VIDEO_MAX_BYTES = 50.megabytes
  VIDEO_MAX_MS = 60_000

  belongs_to :conversation
  belongs_to :user, optional: true
  belongs_to :checkin, optional: true
  belongs_to :story, optional: true
  belongs_to :target_user, class_name: "User", optional: true
  # Los reportes se quedan aunque se borre el mensaje (el admin los ve con target null).
  has_many :reports, as: :target, dependent: nil

  has_one_attached :photo do |attachable|
    attachable.variant :display, resize_to_limit: [ 1600, 1600 ], format: :jpeg, saver: { quality: 82 }
  end
  has_one_attached :video
  has_one_attached :poster do |attachable|
    attachable.variant :display, resize_to_limit: [ 1080, 1080 ], format: :jpeg, saver: { quality: 80 }
  end

  normalizes :body, with: ->(body) { body.to_s.strip.presence }

  validates :kind, inclusion: { in: KINDS }
  validates :system_event, inclusion: { in: SYSTEM_EVENTS }, if: -> { kind == "system" }
  validates :body, length: { maximum: BODY_MAX }
  validates :duration_ms, numericality: { only_integer: true, greater_than: 0, less_than_or_equal_to: VIDEO_MAX_MS }, allow_nil: true
  validate :content_present, on: :create
  validate :media_types, on: :create
  validate :shareable_checkin, on: :create
  validate :repliable_story, on: :create

  after_create :touch_conversation
  # En el chat las menciones solo son links: el aviso ya es el del mensaje.
  after_create :sync_mentions, unless: -> { system? || body.blank? }
  after_create_commit :deliver

  scope :live, -> { where(deleted_at: nil) }

  # Ids de quienes `user` no ve en el chat: a quienes bloqueó y los suspendidos (SQL para subconsultas).
  def self.hidden_senders_sql(user)
    "SELECT blocked_id FROM blocks WHERE blocker_id = #{user.id.to_i} UNION SELECT id FROM users WHERE banned_at IS NOT NULL"
  end

  # Lo que ve `member`: desde que entró, sin mensajes de quienes bloqueó ni de suspendidos.
  scope :visible_to_member, ->(member) {
    where(conversation_id: member.conversation_id).where(created_at: member.joined_at..)
      .where("messages.user_id IS NULL OR messages.user_id NOT IN (#{hidden_senders_sql(member.user)})")
  }
  scope :with_includes, -> {
    preload(mentions: :mentionable).includes(:target_user, user: { avatar_attachment: :blob }, photo_attachment: :blob, video_attachment: :blob,
      poster_attachment: :blob, checkin: [ :cafe, { user: { avatar_attachment: :blob } }, { photo_attachment: :blob } ],
      story: [ { media_attachment: :blob }, { poster_attachment: :blob }, :user ])
  }

  def deleted? = deleted_at.present?
  def system? = kind == "system"

  # Borra el contenido (texto, fotos/videos, calificación, story) y deja "Mensaje eliminado".
  def soft_delete!
    return if deleted?

    transaction do
      mentions.delete_all
      update_columns(body: nil, checkin_id: nil, story_id: nil, duration_ms: nil, deleted_at: Time.current, updated_at: Time.current)
      [ photo, video, poster ].each { _1.purge_later if _1.attached? }
    end
    Chat.broadcast_message(self, notify: false)
  end

  private
    def mention_text = body
    def mention_author = user

    def touch_conversation
      conversation.update_columns(last_message_at: created_at, updated_at: created_at)
      return if system? || user_id.nil?

      # Tu primer mensaje saca la conversación de Desconocidos; lo tuyo ya está leído.
      conversation.members.where(user_id: user_id).update_all(
        [ "folder = 'inbox', last_read_message_id = GREATEST(COALESCE(last_read_message_id, 0), ?), updated_at = ?", id, Time.current ]
      )
    end

    # El mensaje ya está guardado: un problema al avisar en tiempo real no debe tumbar el request.
    def deliver
      Chat.broadcast_message(self, notify: !system?)
    rescue StandardError => e
      Rails.logger.error("[chat] broadcast del mensaje #{id} falló: #{e.class}: #{e.message}")
    end

    def content_present
      case kind
      when "text" then errors.add(:base, :message_empty) if body.blank?
      when "photo" then errors.add(:photo, :blank) unless photo.attached?
      when "video" then errors.add(:video, :blank) unless video.attached?
      when "checkin" then errors.add(:checkin, :blank) unless checkin
      when "story_reply"
        errors.add(:body, :blank) if body.blank?
        errors.add(:story, :blank) unless story
      end
    end

    def media_types
      if photo.attached?
        errors.add(:photo, :image_type) unless photo.blob.content_type.in?(Checkin::PHOTO_TYPES)
        errors.add(:photo, :too_heavy) if photo.blob.byte_size > Checkin::PHOTO_MAX_BYTES
      end
      if video.attached?
        errors.add(:video, :video_type) unless video.blob.content_type.in?(VIDEO_TYPES)
        errors.add(:video, :video_too_heavy) if video.blob.byte_size > VIDEO_MAX_BYTES
      end
      if poster.attached?
        errors.add(:poster, :image_type) unless poster.blob.content_type.in?(Checkin::PHOTO_TYPES)
        errors.add(:poster, :too_heavy) if poster.blob.byte_size > Checkin::PHOTO_MAX_BYTES
      end
    end

    # Solo se comparten calificaciones que quien manda puede ver.
    def shareable_checkin
      return unless checkin && user

      errors.add(:checkin, :invalid) unless Checkin.visible_both_ways(user).exists?(checkin.id)
    end

    def repliable_story
      return unless story && user

      errors.add(:story, :invalid) unless story.live? && story.user_id != user_id && Story.visible_to(user).exists?(story.id)
    end
end
