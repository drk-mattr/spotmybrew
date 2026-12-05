# Reporte de contenido objetable (un check-in, un comentario, un usuario, un mensaje o una story). Se revisan a mano en menos de 24 h;
# cada reporte nuevo avisa por correo a REPORTS_EMAIL si está configurado.
class Report < ApplicationRecord
  REASONS = %w[spam ofensivo inapropiado otro].freeze
  TARGET_TYPES = { "checkin" => "Checkin", "comment" => "Comment", "user" => "User", "message" => "Message", "story" => "Story" }.freeze

  belongs_to :reporter, class_name: "User"
  belongs_to :target, polymorphic: true

  validates :reason, inclusion: { in: REASONS, message: :invalid }
  validates :details, length: { maximum: 500 }
  validates :target_type, inclusion: { in: TARGET_TYPES.values }
  validate :not_self

  after_create_commit :notify_moderators

  # Busca lo reportado a partir de "checkin" | "comment" | "user" | "message" | "story" y su id (o username para
  # usuarios). Un mensaje solo lo reporta un miembro de su conversación; una story, quien la puede ver.
  def self.find_target(type, id, viewer: nil)
    case type.to_s
    when "checkin" then Checkin.find(id)
    when "comment" then Comment.find(id)
    when "message" then Message.where(conversation_id: ConversationMember.active.where(user_id: viewer&.id).select(:conversation_id)).find(id)
    when "story" then Story.visible_to(viewer).find(id)
    when "user" then User.find_by(id: id.to_s[/\A\d+\z/]) || User.find_by!(username: id.to_s.downcase.delete_prefix("@"))
    else raise ArgumentError, "target_type no válido"
    end
  end

  private
    def not_self
      own = target.is_a?(User) ? target_id == reporter_id : target.respond_to?(:user_id) && target.user_id == reporter_id
      errors.add(:base, :cannot_report_self) if reporter_id && target && own
    end

    def notify_moderators
      ReportMailer.created(self).deliver_later if ENV["REPORTS_EMAIL"].present?
    end
end
