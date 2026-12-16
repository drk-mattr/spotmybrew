# Aviso para un usuario: alguien (actor) hizo algo (kind) que le importa.
class Notification < ApplicationRecord
  KINDS = %w[follow like claim comment repost friend_post invite_joined follow_request follow_accepted mention].freeze
  # Kind cuyo push depende de otro setting (User::PUSH_KINDS).
  PUSH_SETTING = { "follow_accepted" => "follow_request" }.freeze
  # Seguir → dejar de seguir → seguir no vuelve a avisar dentro de esta ventana.
  DEDUPE_WINDOW = 24.hours

  belongs_to :recipient, class_name: "User", inverse_of: :notifications
  belongs_to :actor, class_name: "User"
  belongs_to :subject, polymorphic: true, optional: true

  has_many :push_deliveries, dependent: nil

  validates :kind, inclusion: { in: KINDS }

  # Cada aviso nuevo (no los que solo se tocan por dedupe) manda push si el destinatario lo quiere.
  after_create_commit :enqueue_push

  scope :unread, -> { where(read_at: nil) }
  # Sin avisos de usuarios que el destinatario bloqueó ni de usuarios suspendidos.
  scope :visible_to, ->(user) { where.not(actor_id: user.blocked_ids).where.not(actor_id: User.banned.select(:id)) }
  scope :with_includes, -> { includes(:subject, actor: { avatar_attachment: :blob }) }

  # Crea el aviso salvo que ya haya uno igual reciente (solo se toca) o que sea para uno mismo.
  # `dedupe_window: nil` = sin ventana: nunca hay dos iguales (likes: uno por persona y check-in).
  def self.deliver(recipient:, actor:, kind:, subject: nil, dedupe_window: DEDUPE_WINDOW)
    return if recipient.nil? || actor.nil? || recipient.id == actor.id
    return if recipient.blocking?(actor)

    recent = where(recipient: recipient, actor: actor, kind: kind, subject: subject)
    recent = recent.where(created_at: dedupe_window.ago..) if dedupe_window
    recent = recent.order(id: :desc).first
    if recent
      recent.touch
      recent
    else
      create!(recipient: recipient, actor: actor, kind: kind, subject: subject)
    end
  end

  def self.mark_read(ids = nil)
    scope = unread
    scope = scope.where(id: ids) unless ids.nil?
    scope.update_all(read_at: Time.current, updated_at: Time.current)
  end

  def read?
    read_at.present?
  end

  private
    def enqueue_push
      PushJob.perform_later(id) if recipient.push_enabled?(PUSH_SETTING.fetch(kind, kind)) && recipient.devices.exists?
    end
end
