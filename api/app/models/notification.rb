# Aviso para un usuario: alguien (actor) hizo algo (kind) que le importa.
class Notification < ApplicationRecord
  KINDS = %w[follow].freeze
  # Seguir → dejar de seguir → seguir no vuelve a avisar dentro de esta ventana.
  DEDUPE_WINDOW = 24.hours

  belongs_to :recipient, class_name: "User", inverse_of: :notifications
  belongs_to :actor, class_name: "User"
  belongs_to :subject, polymorphic: true, optional: true

  validates :kind, inclusion: { in: KINDS }

  scope :unread, -> { where(read_at: nil) }
  # Sin avisos de usuarios que el destinatario bloqueó.
  scope :visible_to, ->(user) { where.not(actor_id: user.blocked_ids) }
  scope :with_includes, -> { includes(:subject, actor: { avatar_attachment: :blob }) }

  # Crea el aviso salvo que ya haya uno igual reciente (solo se toca) o que sea para uno mismo.
  def self.deliver(recipient:, actor:, kind:, subject: nil)
    return if recipient.nil? || actor.nil? || recipient.id == actor.id
    return if recipient.blocking?(actor)

    recent = where(recipient: recipient, actor: actor, kind: kind, subject: subject)
      .where(created_at: DEDUPE_WINDOW.ago..).order(id: :desc).first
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
end
