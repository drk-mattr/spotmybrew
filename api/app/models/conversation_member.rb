# Un usuario dentro de una conversación. `folder` = inbox | strangers (desconocidos): cae en strangers si no
# sigues a quien te escribe/agrega y nunca habías escrito ahí; pasa a inbox con tu primer mensaje.
# Ves los mensajes desde `joined_at`; `left_at` = te saliste (o borraste el chat directo).
class ConversationMember < ApplicationRecord
  ROLES = %w[admin member].freeze
  FOLDERS = %w[inbox strangers].freeze
  # La app avisa por el canal qué conversación está viendo; vale este tiempo (la app lo repite).
  VIEWING_TTL = 2.minutes
  MUTED_FOREVER = Time.utc(9999, 12, 31)

  belongs_to :conversation
  belongs_to :user

  validates :role, inclusion: { in: ROLES }
  validates :folder, inclusion: { in: FOLDERS }

  scope :active, -> { where(left_at: nil) }

  # inbox si `user` sigue a `other` (quien le escribe o lo agrega) o ya había escrito en `conversation`.
  def self.folder_for(user, other, conversation: nil)
    return "inbox" if user.following?(other)
    return "inbox" if conversation && conversation.messages.where(user_id: user.id).where.not(kind: "system").exists?

    "strangers"
  end

  def left? = left_at.present?
  def admin? = role == "admin"
  def muted? = muted_until.present? && muted_until.future?
  def viewing? = viewing_at.present? && viewing_at > VIEWING_TTL.ago

  # Vuelve a una conversación que había dejado: solo ve lo nuevo.
  def rejoin!(by:)
    folder = by.id == user_id ? "inbox" : self.class.folder_for(user, by, conversation: conversation)
    update!(left_at: nil, joined_at: Time.current, folder: folder, last_read_message_id: nil, stranger_push_at: nil)
  end

  def mark_read!(message_id)
    return if last_read_message_id && last_read_message_id >= message_id

    update_columns(last_read_message_id: message_id, updated_at: Time.current)
  end

  def mute!(on)
    update!(muted_until: on ? MUTED_FOREVER : nil)
  end
end
